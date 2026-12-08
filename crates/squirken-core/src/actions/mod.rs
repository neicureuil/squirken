//! CI workflows on a repository's forge (GitHub Actions, Gitea Actions, Azure Pipelines): what runs by hand, the latest runs and their jobs.

mod azure;
mod github;
mod inputs;

use crate::forge::{ForgeKind, Target};
pub use crate::pulls::CheckState;

/// What a manual run's input takes.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum InputKind {
    Text,
    Boolean,
    Number,
    /// One of these options.
    Choice(Vec<String>),
    /// A deployment environment's name.
    Environment,
}

/// An input a manual run asks for (`on.workflow_dispatch.inputs`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WorkflowInput {
    pub name: String,
    pub description: String,
    pub kind: InputKind,
    /// Its default, as text (`true` / `false` for a boolean); empty when none.
    pub default: String,
    pub required: bool,
}

/// A workflow (Azure DevOps: a pipeline) of the repository.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Workflow {
    /// What the forge runs it by.
    pub id: String,
    pub name: String,
    /// What ties its runs to it: its file's name (Azure DevOps: the pipeline's id).
    pub key: String,
    /// Whether it can be run by hand.
    pub dispatchable: bool,
    pub inputs: Vec<WorkflowInput>,
}

/// A run of a workflow.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WorkflowRun {
    pub id: u64,
    /// Its workflow's name.
    pub workflow: String,
    /// Its workflow's [`Workflow::key`].
    pub key: String,
    pub title: String,
    /// Its number on the forge (Azure DevOps: the build number, `20241201.3`).
    pub number: String,
    pub branch: String,
    /// What started it (`push`, `workflow_dispatch`, `manual`…).
    pub event: String,
    pub actor: String,
    pub state: CheckState,
    /// Last update, Unix seconds.
    pub updated: i64,
    /// Its page on the forge.
    pub url: String,
}

/// A step of a job.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RunStep {
    pub name: String,
    pub state: CheckState,
}

/// A job of a run, with its steps.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RunJob {
    pub name: String,
    pub state: CheckState,
    /// Its log's page.
    pub url: Option<String>,
    pub steps: Vec<RunStep>,
}

/// A run with its jobs.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RunDetail {
    pub run: WorkflowRun,
    pub jobs: Vec<RunJob>,
}

/// What a forge can do to a run.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Support {
    /// Run every job again.
    pub rerun_all: bool,
    /// Run the failed jobs again.
    pub rerun_failed: bool,
    pub cancel: bool,
}

/// What `kind`'s forge can do to a run.
pub fn support(kind: ForgeKind) -> Support {
    match kind {
        ForgeKind::GitHub | ForgeKind::Gitea => Support { rerun_all: true, rerun_failed: true, cancel: true },
        ForgeKind::AzureDevOps => Support { rerun_all: false, rerun_failed: true, cancel: true },
    }
}

/// The repository's active workflows, with the inputs of the ones that run by hand.
pub async fn workflows(target: Target) -> Result<Vec<Workflow>, String> {
    match target.account.kind {
        ForgeKind::GitHub | ForgeKind::Gitea => github::workflows(&target).await,
        ForgeKind::AzureDevOps => azure::workflows(&target).await,
    }
}

/// The latest runs, newest first.
pub async fn runs(target: Target) -> Result<Vec<WorkflowRun>, String> {
    match target.account.kind {
        ForgeKind::GitHub | ForgeKind::Gitea => github::runs(&target).await,
        ForgeKind::AzureDevOps => azure::runs(&target).await,
    }
}

/// Run `id` with its jobs.
pub async fn run_detail(target: Target, id: u64) -> Result<RunDetail, String> {
    match target.account.kind {
        ForgeKind::GitHub | ForgeKind::Gitea => github::run_detail(&target, id).await,
        ForgeKind::AzureDevOps => azure::run_detail(&target, id).await,
    }
}

/// Run `workflow` by hand on `reference` (a branch's name or `refs/tags/<tag>`) with these inputs.
pub async fn dispatch(
    target: Target,
    workflow: String,
    reference: String,
    inputs: Vec<(String, String)>,
) -> Result<(), String> {
    match target.account.kind {
        ForgeKind::GitHub | ForgeKind::Gitea => github::dispatch(&target, &workflow, &reference, inputs).await,
        ForgeKind::AzureDevOps => azure::dispatch(&target, &workflow, &reference).await,
    }
}

/// The full ref of a dispatch target: a branch's name becomes `refs/heads/<name>`, a full ref stays.
fn full_ref(reference: &str) -> String {
    if reference.starts_with("refs/") { reference.to_string() } else { format!("refs/heads/{reference}") }
}

/// A ref as shown to the user: the branch's or the tag's name.
pub fn ref_label(reference: &str) -> &str {
    reference.strip_prefix("refs/tags/").or_else(|| reference.strip_prefix("refs/heads/")).unwrap_or(reference)
}

/// Run `id` again: every job, or only the failed ones.
pub async fn rerun(target: Target, id: u64, failed_only: bool) -> Result<(), String> {
    match target.account.kind {
        ForgeKind::GitHub | ForgeKind::Gitea => github::rerun(&target, id, failed_only).await,
        ForgeKind::AzureDevOps => azure::rerun(&target, id).await,
    }
}

/// Cancel run `id`.
pub async fn cancel(target: Target, id: u64) -> Result<(), String> {
    match target.account.kind {
        ForgeKind::GitHub | ForgeKind::Gitea => github::cancel(&target, id).await,
        ForgeKind::AzureDevOps => azure::cancel(&target, id).await,
    }
}

/// The file name of a workflow path (`.github/workflows/ci.yml@refs/heads/main` → `ci.yml`).
fn file_name(path: &str) -> &str {
    let path = path.split_once('@').map_or(path, |(file, _)| file);
    path.rsplit_once('/').map_or(path, |(_, name)| name)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_dispatch_target_is_a_branch_or_a_tag() {
        assert_eq!(full_ref("main"), "refs/heads/main");
        assert_eq!(full_ref("refs/tags/v1.0"), "refs/tags/v1.0");
        assert_eq!((ref_label("main"), ref_label("refs/tags/v1.0")), ("main", "v1.0"));
    }
}
