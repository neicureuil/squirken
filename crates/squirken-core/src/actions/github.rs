//! GitHub Actions over its REST API; Gitea answers the same routes, Forgejo (connected as a Gitea) with its own fields and fewer routes.

use futures::StreamExt;
use serde::Deserialize;
use serde_json::json;

use super::inputs::parse_inputs;
use super::{RunDetail, RunJob, RunStep, Workflow, WorkflowRun, file_name};
use crate::forge::{ForgeKind, Target, json, json_if_found, parse_time, send, text};
use crate::pulls::{CheckState, run_state};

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

/// An entry of a directory listing (`contents/{path}`).
#[derive(Deserialize)]
struct DirEntry {
    name: String,
    path: String,
}

impl DirEntry {
    /// The workflow this file defines, if it is one.
    fn entry(self) -> Option<WorkflowEntry> {
        let yaml = self.name.ends_with(".yml") || self.name.ends_with(".yaml");
        yaml.then(|| WorkflowEntry {
            id: self.name.clone().into(),
            name: self.name,
            path: self.path,
            state: "active".into(),
        })
    }
}

#[derive(Deserialize)]
struct Runs {
    #[serde(default)]
    workflow_runs: Vec<AnyRun>,
}

/// A run as its server describes it; Forgejo's is told apart by its `index_in_repo`.
#[derive(Deserialize)]
#[serde(untagged)]
enum AnyRun {
    Forgejo(ForgejoRun),
    GitHub(Run),
}

impl AnyRun {
    fn run(self) -> WorkflowRun {
        match self {
            AnyRun::Forgejo(run) => run.run(),
            AnyRun::GitHub(run) => run.run(),
        }
    }
}

#[derive(Deserialize)]
struct ForgejoRun {
    id: u64,
    index_in_repo: u64,
    #[serde(default)]
    title: String,
    /// The workflow's file name.
    #[serde(default)]
    workflow_id: String,
    /// The branch or tag, `#12` for a pull request.
    #[serde(default)]
    prettyref: String,
    #[serde(default)]
    trigger_event: String,
    trigger_user: Option<Actor>,
    #[serde(default)]
    status: String,
    #[serde(default)]
    updated: String,
    #[serde(default)]
    html_url: String,
}

impl ForgejoRun {
    fn run(self) -> WorkflowRun {
        WorkflowRun {
            id: self.id,
            workflow: self.workflow_id.clone(),
            key: self.workflow_id,
            title: self.title,
            number: self.index_in_repo.to_string(),
            branch: self.prettyref,
            event: self.trigger_event,
            actor: self.trigger_user.map(|u| u.login).unwrap_or_default(),
            state: run_state(&self.status, None),
            updated: parse_time(&self.updated),
            url: self.html_url,
        }
    }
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

/// A run's jobs: wrapped on GitHub and Gitea, a bare list without their steps on Forgejo.
#[derive(Deserialize)]
#[serde(untagged)]
enum Jobs {
    Forgejo(Vec<Job>),
    GitHub {
        #[serde(default)]
        jobs: Vec<Job>,
    },
}

#[derive(Deserialize)]
struct Job {
    #[serde(default)]
    id: u64,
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
    fn state(&self) -> CheckState {
        run_state(&self.status, self.conclusion.as_deref())
    }

    fn failed(&self) -> bool {
        self.state() == CheckState::Failure
    }

    fn job(self) -> RunJob {
        RunJob {
            state: self.state(),
            name: self.name,
            url: self.html_url.filter(|u| !u.is_empty()),
            steps: self
                .steps
                .into_iter()
                .map(|s| RunStep {
                    state: run_state(&s.status, s.conclusion.as_deref()),
                    // Forgejo names an unnamed step after its whole script.
                    name: s.name.lines().next().unwrap_or_default().to_string(),
                })
                .collect(),
        }
    }
}

// --- calls ------------------------------------------------------------------

/// Workflow files or jobs read at once.
const PARALLEL_READS: usize = 4;

/// Where Forgejo looks for workflows: the first of these directories that exists.
const FORGEJO_WORKFLOW_DIRS: [&str; 3] = [".forgejo/workflows", ".gitea/workflows", ".github/workflows"];

/// The workflows of a Forgejo, which has no route to list them: the files of their directory.
async fn forgejo_workflows(api: &Api) -> Result<Vec<WorkflowEntry>, String> {
    for dir in FORGEJO_WORKFLOW_DIRS {
        if let Some(files) = json_if_found::<Vec<DirEntry>>(api.get(&format!("contents/{dir}"))).await? {
            return Ok(files.into_iter().filter_map(DirEntry::entry).collect());
        }
    }
    Ok(Vec::new())
}

async fn run_jobs(api: &Api, run: u64) -> Result<Jobs, String> {
    json(api.list(&format!("actions/runs/{run}/jobs"), 100)).await
}

/// Job `id` alone, with its steps.
async fn read_job(api: &Api, id: u64) -> Result<Job, String> {
    json(api.get(&format!("actions/jobs/{id}"))).await
}

/// Re-run the failed ones of a Forgejo run's `jobs`, one by one: it has no route for them all.
async fn forgejo_rerun_failed(api: &Api, jobs: Vec<Job>) -> Result<(), String> {
    for failed in jobs.into_iter().filter(Job::failed) {
        // Re-running a job restarts the ones that need it: this one may be running again already.
        if read_job(api, failed.id).await?.failed() {
            send(api.post(&format!("actions/jobs/{}/rerun", failed.id))).await?;
        }
    }
    Ok(())
}

pub(super) async fn workflows(target: &Target) -> Result<Vec<Workflow>, String> {
    let api = api(target)?;
    let request = api.list("actions/workflows", 100);
    let listed = if api.gitea {
        match json_if_found::<Workflows>(request).await? {
            Some(list) => list.workflows,
            None => forgejo_workflows(&api).await?,
        }
    } else {
        json::<Workflows>(request).await?.workflows
    };
    let active: Vec<WorkflowEntry> = listed.into_iter().filter(|w| w.state == "active").collect();
    // A request per file: a few at a time, in order.
    let paths: Vec<String> = active.iter().map(|w| w.path.clone()).collect();
    let api = &api;
    let reads = futures::stream::iter(paths).map(|path| async move { api.file(&path).await });
    let files: Vec<_> = reads.buffered(PARALLEL_READS).collect().await;
    Ok(active.into_iter().zip(files).map(|(w, file)| w.workflow(file.ok().as_deref())).collect())
}

pub(super) async fn runs(target: &Target) -> Result<Vec<WorkflowRun>, String> {
    let api = api(target)?;
    let runs: Runs = json(api.list("actions/runs", 30)).await?;
    Ok(runs.workflow_runs.into_iter().map(AnyRun::run).collect())
}

pub(super) async fn run_detail(target: &Target, id: u64) -> Result<RunDetail, String> {
    let api = api(target)?;
    let (run, jobs) = futures::join!(
        json::<AnyRun>(api.get(&format!("actions/runs/{id}"))),
        run_jobs(&api, id),
    );
    let jobs = match jobs? {
        Jobs::GitHub { jobs } => jobs,
        Jobs::Forgejo(jobs) => {
            let api = &api;
            let reads = futures::stream::iter(jobs).map(|listed| async move {
                // Forgejo only gives the steps one job at a time; without them the job still shows.
                read_job(api, listed.id).await.unwrap_or(listed)
            });
            reads.buffered(PARALLEL_READS).collect().await
        }
    };
    Ok(RunDetail { run: run?.run(), jobs: jobs.into_iter().map(Job::job).collect() })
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
    if failed_only
        && api.gitea
        && let Jobs::Forgejo(jobs) = run_jobs(&api, id).await?
    {
        return forgejo_rerun_failed(&api, jobs).await;
    }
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
        let runs: Vec<WorkflowRun> = runs.workflow_runs.into_iter().map(AnyRun::run).collect();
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
        let Jobs::GitHub { jobs } = jobs else { panic!("read as Forgejo's") };
        let job = jobs.into_iter().next().unwrap().job();
        assert_eq!((job.name.as_str(), job.state, job.url.as_deref()), ("test", Pending, Some("https://x/job/1")));
        assert_eq!(job.steps.iter().map(|s| s.state).collect::<Vec<_>>(), [Success, Pending]);
    }

    #[test]
    fn forgejo_runs_and_jobs_decode() {
        let runs: Runs = serde_json::from_str(
            r##"{"workflow_runs":[{"id":205230,"title":"Update alpine","workflow_id":"ci.yml","index_in_repo":6729,
                "prettyref":"#1171","event":"pull_request","trigger_event":"pull_request_target","status":"failure",
                "started":null,"updated":"1970-01-01T00:01:00Z","trigger_user":{"login":"dana"},
                "html_url":"https://code.example.org/acme/app/actions/runs/6729"}]}"##,
        )
        .unwrap();
        let run = runs.workflow_runs.into_iter().next().unwrap().run();
        assert_eq!((run.id, run.title.as_str(), run.number.as_str()), (205230, "Update alpine", "6729"));
        assert_eq!((run.workflow.as_str(), run.key.as_str(), run.branch.as_str()), ("ci.yml", "ci.yml", "#1171"));
        assert_eq!((run.actor.as_str(), run.state, run.updated), ("dana", Failure, 60));
        assert_eq!(run.event, "pull_request_target");

        let jobs: Jobs = serde_json::from_str(
            r#"[{"id":441215,"name":"test","needs":null,"status":"running","html_url":"https://x/jobs/0","steps":[
                {"number":0,"name":"Set up job","status":"success"},
                {"number":1,"name":"make\nmake test","status":"running"}]}]"#,
        )
        .unwrap();
        let Jobs::Forgejo(jobs) = jobs else { panic!("read as GitHub's") };
        let job = jobs.into_iter().next().unwrap().job();
        assert_eq!((job.name.as_str(), job.state), ("test", Pending));
        let steps: Vec<_> = job.steps.iter().map(|s| (s.name.as_str(), s.state)).collect();
        assert_eq!(steps, [("Set up job", Success), ("make", Pending)]);
    }

    /// A Forgejo whose run 1 has jobs 1 (passed), 2 (failed), 3 (failed, needs 2) and 4 (failed), and the jobs re-run.
    fn fake_forgejo() -> (Target, std::sync::Arc<std::sync::Mutex<Vec<usize>>>) {
        use std::io::{BufRead, BufReader, Write};
        let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let url = format!("http://{}", listener.local_addr().unwrap());
        let reruns = std::sync::Arc::new(std::sync::Mutex::new(Vec::new()));
        let log = reruns.clone();
        std::thread::spawn(move || {
            let mut status = ["success", "failure", "failure", "failure"];
            for stream in listener.incoming() {
                let mut stream = stream.unwrap();
                let lines = BufReader::new(&stream).lines().map(Result::unwrap);
                let head: Vec<String> = lines.take_while(|l| !l.is_empty()).collect();
                let path = head[0].split([' ', '?']).nth(1).unwrap().strip_prefix("/api/v1/repos/acme/app/").unwrap();
                let job = |i: usize| format!(r#"{{"id":{},"status":"{}"}}"#, i + 1, status[i]);
                let (code, body) = match path.split('/').collect::<Vec<_>>()[..] {
                    ["actions", "runs", "1", "jobs"] => (200, format!("[{}]", (0..4).map(job).collect::<Vec<_>>().join(","))),
                    ["actions", "jobs", id] => (200, job(id.parse::<usize>().unwrap() - 1)),
                    ["actions", "jobs", id, "rerun"] => {
                        let id: usize = id.parse().unwrap();
                        let done = status[id - 1] == "failure";
                        log.lock().unwrap().push(id);
                        status[id - 1] = "waiting";
                        if id == 2 {
                            status[2] = "blocked";
                        }
                        (if done { 204 } else { 400 }, String::new())
                    }
                    ["contents", ".gitea", "workflows"] => {
                        let file = |name: &str| json!({ "name": name, "path": format!(".gitea/workflows/{name}") });
                        (200, json!([file("ci.yml"), file("README.md")]).to_string())
                    }
                    ["raw", ".gitea", "workflows", "ci.yml"] => (200, "on: workflow_dispatch".into()),
                    _ => (404, String::new()),
                };
                let length = if code == 204 { String::new() } else { format!("Content-Length: {}\r\n", body.len()) };
                write!(stream, "HTTP/1.1 {code} X\r\n{length}Connection: close\r\n\r\n{body}").unwrap();
            }
        });
        let target = Target {
            account: crate::forge::ForgeAccount { kind: ForgeKind::Gitea, url: Some(url), login: "dana".into() },
            token: "token".into(),
            slug: crate::forge::RepoSlug { owner: "acme".into(), name: "app".into() },
        };
        (target, reruns)
    }

    #[tokio::test]
    async fn forgejo_workflows_are_the_yaml_files_of_their_directory() {
        let (target, _) = fake_forgejo();
        let workflows = workflows(&target).await.unwrap();
        let found: Vec<_> = workflows.iter().map(|w| (w.id.as_str(), w.key.as_str(), w.dispatchable)).collect();
        assert_eq!(found, [("ci.yml", "ci.yml", true)]);
    }

    #[tokio::test]
    async fn forgejo_reruns_each_failed_job_once() {
        let (target, reruns) = fake_forgejo();
        assert_eq!(rerun(&target, 1, true).await, Ok(()));
        // Job 3 restarted with job 2, which it needs.
        assert_eq!(*reruns.lock().unwrap(), [2, 4]);
    }
}
