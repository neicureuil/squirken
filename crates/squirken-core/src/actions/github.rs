//! GitHub Actions over its REST API; Gitea's Actions answer the same routes, so these calls serve both.

use futures::StreamExt;
use serde::Deserialize;
use serde_json::json;

use super::inputs::parse_inputs;
use super::{RunDetail, RunJob, RunStep, Workflow, WorkflowRun, file_name};
use crate::forge::{ForgeKind, Target, json, parse_time, send, text};
use crate::pulls::run_state;

/// A client for the repository's API on GitHub or a Gitea.
struct Api {
    client: crate::forge::Http,
    /// `…/repos/{owner}/{name}`.
    repo: String,
    gitea: bool,
}

fn api(target: &Target) -> Result<Api, String> {
    if target.account.kind == ForgeKind::Gitea {
        let base = crate::gitea::api_base(&target.server()?);
        let repo = crate::github::repo_url(&base, target);
        Ok(Api { client: crate::gitea::client(&target.token)?, repo, gitea: true })
    } else {
        let repo = crate::github::repo_url(crate::github::API, target);
        Ok(Api { client: crate::github::rest_client(&target.token)?, repo, gitea: false })
    }
}

impl Api {
    fn get(&self, path: &str) -> reqwest::RequestBuilder {
        self.client.get(format!("{}/{path}", self.repo))
    }

    fn post(&self, path: &str) -> reqwest::RequestBuilder {
        self.client.post(format!("{}/{path}", self.repo))
    }

    /// A listing of up to `count` items (GitHub's `per_page`, Gitea's `limit`).
    fn list(&self, path: &str, count: u32) -> reqwest::RequestBuilder {
        self.get(path).query(&[(if self.gitea { "limit" } else { "per_page" }, count)])
    }

    /// A file's text on the default branch.
    async fn file(&self, path: &str) -> Result<String, String> {
        let request = if self.gitea {
            self.get(&format!("raw/{path}"))
        } else {
            self.get(&format!("contents/{path}")).header(reqwest::header::ACCEPT, "application/vnd.github.raw")
        };
        text(request).await
    }
}

// --- decoding ---------------------------------------------------------------

#[derive(Deserialize)]
struct Workflows {
    #[serde(default)]
    workflows: Vec<WorkflowEntry>,
}

#[derive(Deserialize)]
struct WorkflowEntry {
    /// A number on GitHub, the file's name on Gitea.
    id: serde_json::Value,
    #[serde(default)]
    name: String,
    #[serde(default)]
    path: String,
    #[serde(default)]
    state: String,
}

impl WorkflowEntry {
    /// The workflow, with the inputs read from its file (`None`: unreadable, so not run by hand).
    fn workflow(self, file: Option<&str>) -> Workflow {
        let inputs = file.and_then(parse_inputs);
        let key = file_name(&self.path).to_string();
        Workflow {
            id: match self.id {
                serde_json::Value::String(id) => id,
                id => id.to_string(),
            },
            name: if self.name.is_empty() { key.clone() } else { self.name },
            key,
            dispatchable: inputs.is_some(),
            inputs: inputs.unwrap_or_default(),
        }
    }
}

#[derive(Deserialize)]
struct Runs {
    #[serde(default)]
    workflow_runs: Vec<Run>,
}

#[derive(Deserialize)]
struct Actor {
    #[serde(default)]
    login: String,
}

#[derive(Deserialize)]
struct Run {
    id: u64,
    /// The workflow's name (GitHub only).
    name: Option<String>,
    #[serde(default)]
    display_title: String,
    #[serde(default)]
    run_number: u64,
    #[serde(default)]
    status: String,
    conclusion: Option<String>,
    head_branch: Option<String>,
    #[serde(default)]
    event: String,
    actor: Option<Actor>,
    #[serde(default)]
    html_url: String,
    /// The workflow's file (`.github/workflows/ci.yml`; Gitea: `ci.yml@refs/heads/main`).
    #[serde(default)]
    path: String,
    #[serde(default)]
    updated_at: String,
}

impl Run {
    fn run(self) -> WorkflowRun {
        let key = file_name(&self.path).to_string();
        WorkflowRun {
            id: self.id,
            workflow: self.name.filter(|n| !n.is_empty()).unwrap_or_else(|| key.clone()),
            key,
            title: self.display_title,
            number: self.run_number.to_string(),
            branch: self.head_branch.unwrap_or_default(),
            event: self.event,
            actor: self.actor.map(|a| a.login).unwrap_or_default(),
            state: run_state(&self.status, self.conclusion.as_deref()),
            updated: parse_time(&self.updated_at),
            url: self.html_url,
        }
    }
}

#[derive(Deserialize)]
struct Jobs {
    #[serde(default)]
    jobs: Vec<Job>,
}

#[derive(Deserialize)]
struct Job {
    #[serde(default)]
    name: String,
    #[serde(default)]
    status: String,
    conclusion: Option<String>,
    html_url: Option<String>,
    #[serde(default)]
    steps: Vec<Step>,
}

#[derive(Deserialize)]
struct Step {
    #[serde(default)]
    name: String,
    #[serde(default)]
    status: String,
    conclusion: Option<String>,
}

impl Job {
    fn job(self) -> RunJob {
        RunJob {
            state: run_state(&self.status, self.conclusion.as_deref()),
            name: self.name,
            url: self.html_url.filter(|u| !u.is_empty()),
            steps: self
                .steps
                .into_iter()
                .map(|s| RunStep { state: run_state(&s.status, s.conclusion.as_deref()), name: s.name })
                .collect(),
        }
    }
}

// --- calls ------------------------------------------------------------------

/// Workflow files read at once.
const WORKFLOW_FILE_READS: usize = 4;

pub(super) async fn workflows(target: &Target) -> Result<Vec<Workflow>, String> {
    let api = api(target)?;
    let list: Workflows = json(api.list("actions/workflows", 100)).await?;
    let active: Vec<WorkflowEntry> = list.workflows.into_iter().filter(|w| w.state == "active").collect();
    // A request per file: a few at a time, in order.
    let paths: Vec<String> = active.iter().map(|w| w.path.clone()).collect();
    let api = &api;
    let reads = futures::stream::iter(paths).map(|path| async move { api.file(&path).await });
    let files: Vec<_> = reads.buffered(WORKFLOW_FILE_READS).collect().await;
    Ok(active.into_iter().zip(files).map(|(w, file)| w.workflow(file.ok().as_deref())).collect())
}

pub(super) async fn runs(target: &Target) -> Result<Vec<WorkflowRun>, String> {
    let api = api(target)?;
    let runs: Runs = json(api.list("actions/runs", 30)).await?;
    Ok(runs.workflow_runs.into_iter().map(Run::run).collect())
}

pub(super) async fn run_detail(target: &Target, id: u64) -> Result<RunDetail, String> {
    let api = api(target)?;
    let (run, jobs) = futures::join!(
        json::<Run>(api.get(&format!("actions/runs/{id}"))),
        json::<Jobs>(api.list(&format!("actions/runs/{id}/jobs"), 100)),
    );
    Ok(RunDetail { run: run?.run(), jobs: jobs?.jobs.into_iter().map(Job::job).collect() })
}

pub(super) async fn dispatch(
    target: &Target,
    workflow: &str,
    reference: &str,
    inputs: Vec<(String, String)>,
) -> Result<(), String> {
    let api = api(target)?;
    // GitHub takes a branch's name or a full ref, Gitea only a full ref.
    let reference = if api.gitea { super::full_ref(reference) } else { reference.to_string() };
    let inputs: serde_json::Map<String, serde_json::Value> =
        inputs.into_iter().map(|(name, value)| (name, value.into())).collect();
    let body = json!({ "ref": reference, "inputs": inputs });
    let request = api.post(&format!("actions/workflows/{workflow}/dispatches")).json(&body);
    send(request).await.map(drop)
}

pub(super) async fn rerun(target: &Target, id: u64, failed_only: bool) -> Result<(), String> {
    let api = api(target)?;
    let route = if failed_only { "rerun-failed-jobs" } else { "rerun" };
    send(api.post(&format!("actions/runs/{id}/{route}"))).await.map(drop)
}

pub(super) async fn cancel(target: &Target, id: u64) -> Result<(), String> {
    let api = api(target)?;
    send(api.post(&format!("actions/runs/{id}/cancel"))).await.map(drop)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::pulls::CheckState::*;

    #[test]
    fn workflows_read_their_id_and_manual_trigger() {
        let list: Workflows = serde_json::from_str(
            r#"{"workflows":[
                {"id":161335,"name":"CI","path":".github/workflows/ci.yml","state":"active"},
                {"id":"deploy.yml","name":"","path":".gitea/workflows/deploy.yml","state":"active"}
            ]}"#,
        )
        .unwrap();
        let mut entries = list.workflows.into_iter();
        let ci = entries.next().unwrap().workflow(Some("on: push"));
        assert_eq!((ci.id.as_str(), ci.name.as_str(), ci.key.as_str()), ("161335", "CI", "ci.yml"));
        assert!(!ci.dispatchable);
        let deploy = entries.next().unwrap().workflow(Some("on:\n  workflow_dispatch:\n    inputs:\n      env: {}"));
        assert_eq!((deploy.id.as_str(), deploy.name.as_str(), deploy.dispatchable), ("deploy.yml", "deploy.yml", true));
        assert_eq!(deploy.inputs.len(), 1);
    }

    #[test]
    fn runs_decode_from_github_and_gitea() {
        let runs: Runs = serde_json::from_str(
            r#"{"workflow_runs":[
                {"id":30433642,"name":"Build","display_title":"Fix the graph","run_number":562,"status":"completed",
                 "conclusion":"failure","head_branch":"main","event":"push","actor":{"login":"dana"},
                 "html_url":"https://github.com/acme/app/actions/runs/30433642","path":".github/workflows/build.yml",
                 "updated_at":"1970-01-01T00:01:00Z"},
                {"id":7,"display_title":"Deploy","run_number":3,"status":"in_progress","conclusion":"",
                 "head_branch":"dev","event":"workflow_dispatch","path":"deploy.yml@refs/heads/dev"},
                {"id":8,"status":"completed","conclusion":"cancelled","path":"deploy.yml@refs/heads/dev"}
            ]}"#,
        )
        .unwrap();
        let runs: Vec<WorkflowRun> = runs.workflow_runs.into_iter().map(Run::run).collect();
        assert_eq!(runs.iter().map(|r| r.state).collect::<Vec<_>>(), [Failure, Pending, Skipped]);
        let first = &runs[0];
        assert_eq!((first.workflow.as_str(), first.key.as_str(), first.number.as_str()), ("Build", "build.yml", "562"));
        assert_eq!((runs[0].actor.as_str(), runs[0].updated), ("dana", 60));
        assert_eq!((runs[1].workflow.as_str(), runs[1].key.as_str()), ("deploy.yml", "deploy.yml"));
    }

    #[test]
    fn jobs_keep_their_steps() {
        let jobs: Jobs = serde_json::from_str(
            r#"{"jobs":[{"name":"test","status":"in_progress","html_url":"https://x/job/1","steps":[
                {"name":"Checkout","status":"completed","conclusion":"success"},
                {"name":"Run tests","status":"in_progress","conclusion":null}]}]}"#,
        )
        .unwrap();
        let job = jobs.jobs.into_iter().next().unwrap().job();
        assert_eq!((job.name.as_str(), job.state, job.url.as_deref()), ("test", Pending, Some("https://x/job/1")));
        assert_eq!(job.steps.iter().map(|s| s.state).collect::<Vec<_>>(), [Success, Pending]);
    }
}
