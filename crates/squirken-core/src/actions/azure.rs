//! Azure Pipelines: the repository's build definitions, their builds and timelines; a run takes its branch only.

use serde::Deserialize;
use serde_json::json;

use super::{CheckState, RunDetail, RunJob, RunStep, Workflow, WorkflowRun};
use crate::azure::{List, client, get, normalize_org, repository_urls, with_auth};
use crate::forge::{Target, json, parse_time, send};

/// The project's build API base.
fn build_url(target: &Target) -> Result<String, String> {
    Ok(format!("{}/{}/_apis/build", normalize_org(&target.server()?), target.slug.owner))
}

#[derive(Deserialize)]
struct Repository {
    id: String,
}

/// The repository's id, which builds and definitions are filtered by.
async fn repository_id(target: &Target) -> Result<String, String> {
    let (_, url) = repository_urls(target)?;
    Ok(json::<Repository>(get(target, url)?).await?.id)
}

fn by_repository(request: reqwest::RequestBuilder, repository: &str) -> reqwest::RequestBuilder {
    request.query(&[("repositoryId", repository), ("repositoryType", "TfsGit")])
}

// --- decoding ---------------------------------------------------------------

#[derive(Deserialize)]
struct Definition {
    id: u64,
    #[serde(default)]
    name: String,
}

#[derive(Deserialize)]
struct Links {
    web: Option<Link>,
}

#[derive(Deserialize)]
struct Link {
    #[serde(default)]
    href: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Person {
    #[serde(default)]
    display_name: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Build {
    id: u64,
    #[serde(default)]
    build_number: String,
    #[serde(default)]
    status: String,
    result: Option<String>,
    #[serde(default)]
    source_branch: String,
    #[serde(default)]
    reason: String,
    requested_for: Option<Person>,
    definition: Option<Definition>,
    #[serde(default)]
    trigger_info: std::collections::HashMap<String, String>,
    finish_time: Option<String>,
    start_time: Option<String>,
    queue_time: Option<String>,
    #[serde(rename = "_links")]
    links: Option<Links>,
}

impl Build {
    fn run(self) -> WorkflowRun {
        let (key, workflow) = self.definition.map(|d| (d.id.to_string(), d.name)).unwrap_or_default();
        let updated = self.finish_time.or(self.start_time).or(self.queue_time);
        WorkflowRun {
            id: self.id,
            title: self.trigger_info.get("ci.message").cloned().unwrap_or_else(|| workflow.clone()),
            workflow,
            key,
            number: self.build_number,
            branch: self.source_branch.strip_prefix("refs/heads/").unwrap_or(&self.source_branch).to_string(),
            event: self.reason,
            actor: self.requested_for.map(|p| p.display_name).unwrap_or_default(),
            state: state_of(&self.status, self.result.as_deref()),
            updated: updated.as_deref().map(parse_time).unwrap_or(0),
            url: self.links.and_then(|l| l.web).map(|w| w.href).unwrap_or_default(),
        }
    }
}

#[derive(Deserialize)]
struct Timeline {
    #[serde(default)]
    records: Vec<Record>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Record {
    id: String,
    parent_id: Option<String>,
    #[serde(rename = "type", default)]
    kind: String,
    #[serde(default)]
    name: String,
    #[serde(default)]
    state: String,
    result: Option<String>,
    #[serde(default)]
    order: i64,
}

/// A build's or timeline record's state from its status and result.
fn state_of(status: &str, result: Option<&str>) -> CheckState {
    match (status, result) {
        ("completed", Some("succeeded" | "partiallySucceeded" | "succeededWithIssues")) => CheckState::Success,
        ("completed", Some("failed")) => CheckState::Failure,
        ("completed", _) => CheckState::Skipped,
        _ => CheckState::Pending,
    }
}

/// A timeline's jobs in order, each with its tasks; `page` is the build's, which a job's log hangs off.
fn jobs_of(mut records: Vec<Record>, page: &str) -> Vec<RunJob> {
    records.sort_by_key(|r| r.order);
    let jobs = records.iter().filter(|r| r.kind == "Job");
    jobs.map(|job| RunJob {
        name: job.name.clone(),
        state: state_of(&job.state, job.result.as_deref()),
        url: (!page.is_empty()).then(|| format!("{page}&view=logs&j={}", job.id)),
        steps: records
            .iter()
            .filter(|r| r.kind == "Task" && r.parent_id.as_deref() == Some(job.id.as_str()))
            .map(|r| RunStep { name: r.name.clone(), state: state_of(&r.state, r.result.as_deref()) })
            .collect(),
    })
    .collect()
}

// --- calls ------------------------------------------------------------------

pub(super) async fn workflows(target: &Target) -> Result<Vec<Workflow>, String> {
    let repository = repository_id(target).await?;
    let request = by_repository(get(target, format!("{}/definitions", build_url(target)?))?, &repository);
    let definitions: List<Definition> = json(request).await?;
    Ok(definitions
        .value
        .into_iter()
        .map(|d| Workflow {
            id: d.id.to_string(),
            key: d.id.to_string(),
            name: d.name,
            dispatchable: true,
            inputs: Vec::new(),
        })
        .collect())
}

pub(super) async fn runs(target: &Target) -> Result<Vec<WorkflowRun>, String> {
    let repository = repository_id(target).await?;
    let request = by_repository(get(target, format!("{}/builds", build_url(target)?))?, &repository);
    let request = request.query(&[("$top", "30")]);
    let builds: List<Build> = json(request).await?;
    Ok(builds.value.into_iter().map(Build::run).collect())
}

pub(super) async fn run_detail(target: &Target, id: u64) -> Result<RunDetail, String> {
    let base = format!("{}/builds/{id}", build_url(target)?);
    let (build, timeline) = futures::join!(
        json::<Build>(get(target, base.clone())?),
        json::<Timeline>(get(target, format!("{base}/timeline"))?),
    );
    let run = build?.run();
    // A build still queued has no timeline yet.
    let jobs = timeline.map(|t| jobs_of(t.records, &run.url)).unwrap_or_default();
    Ok(RunDetail { run, jobs })
}

pub(super) async fn dispatch(target: &Target, definition: &str, branch: &str) -> Result<(), String> {
    let id: u64 = definition.parse().map_err(|_| format!("unknown pipeline {definition}"))?;
    let body = json!({ "definition": { "id": id }, "sourceBranch": format!("refs/heads/{branch}") });
    let request = with_auth(client()?.post(format!("{}/builds", build_url(target)?)), target).json(&body);
    send(request).await.map(drop)
}

/// Run the failed jobs again: Azure DevOps retries a build's failed stages only.
pub(super) async fn rerun(target: &Target, id: u64) -> Result<(), String> {
    let url = format!("{}/builds/{id}", build_url(target)?);
    let request = with_auth(client()?.patch(url), target).query(&[("retry", "true")]).json(&json!({}));
    send(request).await.map(drop)
}

pub(super) async fn cancel(target: &Target, id: u64) -> Result<(), String> {
    let url = format!("{}/builds/{id}", build_url(target)?);
    send(with_auth(client()?.patch(url), target).json(&json!({ "status": "cancelling" }))).await.map(drop)
}

#[cfg(test)]
mod tests {
    use super::*;
    use CheckState::*;

    #[test]
    fn builds_decode_into_runs() {
        let builds: List<Build> = serde_json::from_str(
            r#"{"value":[
                {"id":42,"buildNumber":"20241201.3","status":"completed","result":"failed","sourceBranch":"refs/heads/main",
                 "reason":"individualCI","requestedFor":{"displayName":"Dana"},"definition":{"id":7,"name":"web-ci"},
                 "triggerInfo":{"ci.message":"Fix the build"},"finishTime":"1970-01-01T00:01:00Z",
                 "_links":{"web":{"href":"https://dev.azure.com/org/Site/_build/results?buildId=42"}}},
                {"id":43,"buildNumber":"20241201.4","status":"inProgress","sourceBranch":"refs/heads/dev",
                 "reason":"manual","definition":{"id":7,"name":"web-ci"}}
            ]}"#,
        )
        .unwrap();
        let runs: Vec<WorkflowRun> = builds.value.into_iter().map(Build::run).collect();
        assert_eq!(runs.iter().map(|r| r.state).collect::<Vec<_>>(), [Failure, Pending]);
        let first = &runs[0];
        assert_eq!((first.title.as_str(), first.key.as_str(), first.branch.as_str()), ("Fix the build", "7", "main"));
        assert_eq!((first.actor.as_str(), first.updated, first.number.as_str()), ("Dana", 60, "20241201.3"));
        assert_eq!(runs[1].title, "web-ci");
    }

    #[test]
    fn a_timeline_groups_tasks_under_their_job() {
        let timeline: Timeline = serde_json::from_str(
            r#"{"records":[
                {"id":"t2","parentId":"j1","type":"Task","name":"Test","state":"completed","result":"failed","order":2},
                {"id":"j1","parentId":"p1","type":"Job","name":"Build","state":"completed","result":"failed","order":1},
                {"id":"t1","parentId":"j1","type":"Task","name":"Checkout","state":"completed","result":"succeeded","order":1},
                {"id":"s1","type":"Stage","name":"__default","state":"completed","order":1}
            ]}"#,
        )
        .unwrap();
        let jobs = jobs_of(timeline.records, "https://x/results?buildId=42");
        assert_eq!(jobs.len(), 1);
        assert_eq!((jobs[0].name.as_str(), jobs[0].state), ("Build", Failure));
        assert_eq!(jobs[0].url.as_deref(), Some("https://x/results?buildId=42&view=logs&j=j1"));
        let steps: Vec<(&str, CheckState)> = jobs[0].steps.iter().map(|s| (s.name.as_str(), s.state)).collect();
        assert_eq!(steps, [("Checkout", Success), ("Test", Failure)]);
    }
}
