//! What goes in and out of the controller: `Command`s a front end sends,
//! `Event`s it reacts to, and the opaque completions of background work.

use std::collections::BTreeSet;
use std::path::PathBuf;

use crate::forge::{ForgeKind, RepoEntry};
use crate::actions::{RunDetail, Workflow, WorkflowRun};
use crate::pulls::{MergeMethod, NewPull, PullDetail, PullRequest, ReviewVerdict};
use crate::git::branch::SwitchOutcome;
use crate::git::commit::{AmendBase, CommitDetails};
use crate::git::remote::{Credential, CredentialRequest};
use crate::git::repo::Identity;
use crate::git::stash::AutoStashOutcome;
use crate::git::status::WorkingStatus;
use crate::git::summary::RepoSummary;
use crate::git::{self, GitError};
use crate::transfer::TransferEvent;
use crate::watcher::WatchEvent;

use super::load::{LoadedDiff, RepoData};
use super::state::{DiffRequest, View};

/// A domain intent. Everything a confirmation form collected travels as an
/// argument: the controller keeps no UI state.
#[derive(Debug, Clone)]
pub enum Command {
    // Repository lifecycle
    /// Open a repository (added to the active workspace once it loads).
    OpenRepo(PathBuf),
    /// Reload the open repository and the overview.
    Refresh,
    /// The window gained (true) or lost focus.
    WindowFocused(bool),
    /// Cheap check of the working tree (the UI polls when the watcher failed).
    PollWorkingTree,
    /// The filesystem watcher saw the open repository change (or failed).
    RepoWatch(WatchEvent),

    // Workspaces
    SelectWorkspace(usize),
    /// Select a workspace and open `repo` in it, else its most recent repository (the overview when it has none).
    EnterWorkspace { index: usize, repo: Option<PathBuf> },
    CreateWorkspace(String),
    /// Move the workspace at `from` to index `to` in the rail (the active one stays active).
    MoveWorkspace { from: usize, to: usize },
    /// Rename workspace `index`, set (or clear) its identity override, its color and its icon (`None`: its first letter).
    UpdateWorkspace { index: usize, name: String, identity: Option<Identity>, color: Option<u32>, icon: Option<IconChoice> },
    DeleteWorkspace(usize),
    RemoveRepoFromWorkspace(PathBuf),
    /// Add every repository found under `root`: up to `SCAN_DEPTH` levels
    /// down, or at any depth when `deep`.
    ScanFolder { root: PathBuf, deep: bool },
    RefreshSummaries,
    /// Show (true) or hide the workspace's side-by-side changes: while shown,
    /// every repository's changes in progress (diffs included) are read along
    /// with its summary (`State::changes`).
    ShowWorkspaceChanges(bool),
    FetchAll,
    PullAll,

    // Graph
    LoadMore,
    SelectCommit(String),
    SelectWorkingTree,
    /// Clear the commit selection (and its diff).
    CloseDrawer,
    /// Detached checkout of a commit.
    CheckoutCommit(String),
    SetBranchesHidden { refs: Vec<String>, hidden: bool },
    ToggleSolo(String),
    ClearRefFilter,

    // Branches & tags
    SwitchBranch(String),
    CheckoutRemote(String),
    /// Confirmed after `Prompt::AutoStash`: stash, check out, restore.
    AutoStash(AutoStashTarget),
    /// Branch at `target` (HEAD when `None`), switched to when `checkout`.
    CreateBranch { name: String, target: Option<String>, checkout: bool },
    DeleteBranch(String),
    /// Tag `rev` (HEAD when `None`).
    CreateTag { name: String, rev: Option<String> },
    DeleteTag(String),
    /// Push a tag (its short name) to the current branch's remote, else `origin`.
    PushTag(String),

    // History rewriting
    CherryPick(String),
    /// Cherry-pick these commits onto the current branch together (applied oldest first, whatever their order).
    CherryPickCommits(Vec<String>),
    RevertCommit(String),
    ResetTo { oid: String, mode: git::pick::ResetMode },
    /// Plan rebasing the current branch onto this commit (→ `Prompt::RebaseEditor`).
    PlanRebase(String),
    /// Plan melding these consecutive commits of the current branch into one (→ `Prompt::RebaseEditor`).
    PlanSquash(Vec<String>),
    RebaseSetAction(usize, git::rebase::RebaseAction),
    RebaseMove(usize, i32),
    /// `autostash`: set local changes aside during the rebase, then restore them.
    RunRebase { autostash: bool },
    CancelRebase,

    // Stashes
    /// Stash the ticked paths (all of them → a plain full stash).
    SaveStash { message: String, picked: BTreeSet<String> },
    ApplyStash { index: usize, oid: String, pop: bool },
    DropStash { index: usize, oid: String },

    // Worktrees
    /// Check out `branch` at `path`, creating it at `new_from` first; `open` then opens the worktree.
    CreateWorktree { path: PathBuf, branch: String, new_from: Option<String>, open: bool },
    /// `force`: even with uncommitted changes.
    RemoveWorktree { name: String, force: bool },
    PruneWorktrees,

    // Merging & conflicts
    MergeInto(String),
    /// Confirmed after `Prompt::Conflicts`: run it again, stopping on its conflicts to resolve them.
    ResolveConflicts(ConflictOp),
    /// Abandon the operation in progress (merge, cherry-pick, revert, rebase).
    Abort,
    ShowConflict(String),
    ResolveBlock { path: String, n: usize, pick: git::merge::Pick },
    ResolveFile { path: String, pick: git::merge::Pick },
    MarkResolved(String),

    // Remote transports
    Fetch,
    Pull,
    Push,
    /// Answer `Prompt::ForcePush` with its branch (`None`: the current one).
    ForcePush(Option<String>),
    /// Fast-forward a local branch to its upstream (merges only when it's the current one).
    PullBranch(String),
    PushBranch(String),
    /// Pull, then push if the branch has local commits.
    Sync,
    /// Answer the paused transport's `Prompt::Credentials` (`None` cancels).
    AnswerCredentials(Option<(Credential, bool)>),
    CloneRepo(String),

    // Working tree
    StageFile(String),
    UnstageFile(String),
    DiscardFile(String),
    StageAll,
    UnstageAll,
    /// Stage / discard / unstage one hunk of the file on screen.
    ApplyHunk { index: usize, header: String, op: git::diff::HunkOp },

    // Diff view & editor
    ShowDiff(DiffRequest),
    CloseDiff,
    StartEdit,
    /// Whether the UI's buffer differs from the file on disk.
    EditDirty(bool),
    SaveEdit(String),
    CancelEdit,

    // File browser
    /// Show the open repository's files at a commit or in the working tree; `None` leaves the file browser.
    BrowseFiles(Option<git::tree::TreeSource>),
    /// Open one of the browsed files (repo-relative path).
    OpenFile(String),

    // Pull requests
    /// Re-list the open pull requests, and the merged and closed ones when `closed`.
    RefreshPulls { closed: bool },
    /// Show this pull request's detail (`None`: none).
    SelectPull(Option<u64>),
    /// Open a pull request from local branch `source` (pushed: its upstream is what the forge sees).
    CreatePull { source: String, target: String, title: String, body: String, draft: bool },
    MergePull { number: u64, method: MergeMethod, delete_branch: bool },
    ClosePull(u64),
    ReviewPull { number: u64, verdict: ReviewVerdict, body: String },
    CommentPull { number: u64, body: String },
    /// Check out a pull request's source branch.
    CheckoutPull(u64),
    /// Open a pull request's page on its forge in the browser.
    OpenPullPage(u64),
    /// Open a link of a pull request's text in the browser (http and https only).
    OpenLink(String),

    // Actions
    /// Re-list the latest runs (and the workflows when `workflows`), and re-read the run shown.
    RefreshActions { workflows: bool },
    /// Show this run's jobs (`None`: none).
    SelectRun(Option<u64>),
    /// Run a workflow by hand on a ref of the remote (a branch's name or `refs/tags/<tag>`), with its inputs' values.
    DispatchWorkflow { workflow: String, reference: String, inputs: Vec<(String, String)> },
    /// Run a run again: every job, or only the failed ones.
    RerunRun { id: u64, failed_only: bool },
    /// Cancel a running run.
    CancelRun(u64),

    // Commit composer
    Commit(String),
    SetAmend(bool),

    // Settings & integrations
    SaveIdentity(Identity),
    /// Whether fetch / pull drop remote-tracking branches deleted on the remote.
    SetFetchPrune(bool),
    /// Verify a token and add (or refresh) the account it belongs to. `url`
    /// is the server, for Gitea; GitHub ignores it.
    ConnectForge { kind: ForgeKind, url: Option<String>, token: String },
    /// List (empty query) or search the repositories of the account with this id.
    ForgeSearch { account: String, query: String },
    /// Forget the account with this id and its token.
    DisconnectForge(String),

    // Self-update
    /// Look for a newer release; a background check (`interactive: false`) stays silent when it fails.
    CheckForUpdates { interactive: bool },
    /// Install the release found, when `State::update_app` can be replaced and the release has this system's file.
    InstallUpdate,
    OpenReleasePage,
}

/// The icon `UpdateWorkspace` gives a workspace.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum IconChoice {
    Symbol(String),
    /// Keep the image already stored under this id.
    Image(String),
    /// A new image, as PNG bytes (the front end scales it down first).
    Upload(Vec<u8>),
}

/// An operation that would conflict, as `Prompt::Conflicts` asks about it.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ConflictOp {
    Merge(String),
    CherryPick(String),
    CherryPickCommits(Vec<String>),
    Revert(String),
    /// The plan in `State::rebase`.
    Rebase { autostash: bool },
    ApplyStash { index: usize, oid: String, pop: bool },
}

/// What an auto-stash checkout targets.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum AutoStashTarget {
    Branch(String),
    Commit(String),
}

/// How a notification reads; picks its accent and whether it times out.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum NoticeKind {
    Success,
    Info,
    Error,
}

/// A question only the user can answer; the UI answers with a `Command`.
#[derive(Debug, Clone)]
pub enum Prompt {
    /// Local changes block a checkout → `Command::AutoStash(target)`.
    AutoStash(AutoStashTarget),
    /// The push was rejected as non-fast-forward → `Command::ForcePush`.
    ForcePush { branch: Option<String> },
    /// A transport is paused for credentials → `Command::AnswerCredentials`.
    Credentials(CredentialRequest),
    /// `State::rebase` holds a plan to edit → `RunRebase` / `CancelRebase`.
    RebaseEditor,
    /// `op` would conflict in `files` files, nothing changed yet → `Command::ResolveConflicts(op)`.
    Conflicts { op: ConflictOp, files: usize },
}

/// Which prompt an `Event::PromptClosed` dismisses.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PromptKind {
    RebaseEditor,
    /// The transport that asked for credentials ended (or asked again): an
    /// unanswered credentials question is moot.
    Credentials,
}

/// An edit to the UI-owned commit message.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ComposerEdit {
    /// Fill it with this text, only if it's empty.
    Prefill(String),
    /// Empty it, only if it still reads this text (unedited prefill).
    ClearIf(String),
    Clear,
}

/// Something a front end shows or does in response to an update.
#[derive(Debug, Clone)]
pub enum Event {
    Notify(NoticeKind, String),
    /// Bring this screen up.
    Navigate(View),
    /// A different repository was opened: reset scroll positions.
    RepoSwitched,
    /// The open repository was closed.
    RepoClosed,
    /// `SelectWorkspace` ran; `changed` is false when it was already active.
    WorkspaceSelected { changed: bool },
    /// Git config names this identity (prefills the settings form).
    IdentityDetected(Identity),
    Composer(ComposerEdit),
    Prompt(Prompt),
    PromptClosed(PromptKind),
    /// A hosting account was added (or its token refreshed); carries its id.
    ForgeConnected(String),
    /// A newer release was found (`State::update_release`).
    UpdateAvailable,
    /// The update is installed: quit, the new app opens once this process exits.
    Relaunch,
}

/// A message for `Core::update`: a command, or background work finishing.
#[derive(Debug, Clone)]
pub enum CoreMsg {
    Command(Command),
    Finished(Completion),
}

impl From<Command> for CoreMsg {
    fn from(command: Command) -> Self {
        CoreMsg::Command(command)
    }
}

/// Background work that finished. Opaque to front ends: they only route it
/// back into `update`.
#[derive(Debug, Clone)]
pub struct Completion(pub(crate) Finished);

#[derive(Debug, Clone)]
pub(crate) enum Finished {
    /// A blocking git closure panicked (the message), so its own result never came.
    WorkerPanicked(String),
    RepoLoaded(u64, Result<Box<RepoData>, GitError>),
    /// A "load more": the graph alone, rebuilt `limit` commits deep (repo
    /// generation, limit).
    GraphPage(u64, usize, Result<super::state::NewGraph, GitError>),
    /// A working-tree status read (repo generation, read sequence, whether
    /// it was a poll — which clears `polling` — and the status).
    WorkingTreePolled { generation: u64, seq: u64, poll: bool, result: Result<WorkingStatus, GitError> },
    ScanDone(Vec<PathBuf>),
    SummaryLoaded(PathBuf, Result<RepoSummary, GitError>),
    ChangesLoaded(PathBuf, Result<git::changes::RepoChanges, GitError>),
    BulkDone(PathBuf, Result<(), GitError>),
    /// The details of the commit with this oid.
    CommitDetailsLoaded(String, Result<CommitDetails, GitError>),
    /// A detached checkout (repo generation, its result, the commit).
    CheckoutCommitAttempted(u64, Result<SwitchOutcome, GitError>, String),
    /// A switch to a branch (repo generation, the branch).
    SwitchAttempted(u64, String, Result<SwitchOutcome, GitError>),
    /// A branch was created, then switched to (repo generation, the branch).
    BranchCreated(u64, String, Result<SwitchOutcome, GitError>),
    AutoStashDone(Result<AutoStashOutcome, GitError>),
    WorktreeCreated { generation: u64, path: PathBuf, open: bool, result: Result<(), GitError> },
    /// A git op finished; the string is its success notice (`None` = silent),
    /// then what to re-read.
    GitOpDone(Option<String>, AfterOp, Result<(), GitError>),
    /// A rebase planned (repo generation).
    RebasePlanned(u64, Result<git::rebase::RebasePlan, GitError>),
    /// A rebase, or commits cherry-picked together, run (repo generation, the op a conflict would run again).
    RebaseDone(u64, ConflictOp, Result<git::rebase::RebaseRun, GitError>),
    /// A stopped rebase went on after its conflicts (repo generation).
    RebaseResumed(u64, Result<git::rebase::RebaseRun, GitError>),
    /// The merge of this rev (repo generation, the rev).
    MergeDone(u64, String, Result<git::merge::MergeOutcome, GitError>),
    /// A cherry-pick, revert or stash apply (repo generation, the op, its success notice).
    Applied(u64, ConflictOp, String, Result<git::merge::Applied, GitError>),
    /// A conflicted file parsed for the resolver (diff generation, file).
    ConflictLoaded(u64, Result<git::merge::ConflictFile, GitError>),
    /// A transport's progress or end (repo generation when it started).
    Transfer(u64, TransferEvent),
    /// A diff (diff generation, diff — `None`: the file has no changes).
    DiffLoaded(u64, Result<Option<Box<LoadedDiff>>, GitError>),
    /// A file read for the editor (edit generation, file).
    EditLoaded(u64, Result<git::workfile::EditableFile, GitError>),
    EditSaved(Result<(), GitError>),
    /// The file browser's list (files generation, the paths).
    FilesListed(u64, Result<Vec<String>, GitError>),
    /// A file read for the file browser (file generation, file).
    FileRead(u64, Result<super::state::OpenFile, GitError>),
    /// A commit finished (whether it amended, the new oid).
    CommitDone(bool, Result<String, GitError>),
    AmendBaseLoaded(Result<AmendBase, GitError>),
    ForgeTokenVerified { kind: ForgeKind, url: Option<String>, token: String, result: Result<String, String> },
    ForgeReposLoaded { account: String, result: Result<Vec<RepoEntry>, String> },
    /// A linked account's token, read from the keychain ahead of its first use (account id).
    ForgeTokenLoaded { account: String, token: Option<String> },
    /// A pull request listing (pulls generation, whether the closed ones, its sequence).
    PullsListed { generation: u64, closed: bool, seq: u64, result: Result<Vec<PullRequest>, String> },
    /// A pull request's detail (pulls generation, its number).
    PullLoaded { generation: u64, number: u64, result: Result<Box<PullDetail>, String> },
    /// The source branch's upstream, read before opening `new`.
    PullUpstream { generation: u64, new: NewPull, result: Result<Option<String>, GitError> },
    /// A pull request action finished: its notices, and the pull request to show then (one just opened).
    PullActed { generation: u64, done: String, failed: String, result: Result<Option<u64>, String> },
    /// The workflows (forge generation, listing sequence).
    WorkflowsListed { generation: u64, seq: u64, result: Result<Vec<Workflow>, String> },
    /// The latest runs (forge generation, listing sequence).
    RunsListed { generation: u64, seq: u64, result: Result<Vec<WorkflowRun>, String> },
    /// A run's jobs (forge generation, its id).
    RunLoaded { generation: u64, id: u64, result: Result<Box<RunDetail>, String> },
    /// An action on the workflows finished, with its notices.
    ActionsActed { generation: u64, done: String, failed: String, result: Result<(), String> },
    UpdateChecked { interactive: bool, result: Result<crate::update::Release, String> },
    UpdateInstall(crate::update::InstallEvent),
}

/// What a finished git op re-reads.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum AfterOp {
    /// Everything (refs, graph, status…).
    Reload,
    /// The working-tree status alone (and the diff on screen): the op only
    /// touched the index or working files — no ref, commit or merge state.
    Status,
}

impl From<Finished> for CoreMsg {
    fn from(done: Finished) -> Self {
        CoreMsg::Finished(Completion(done))
    }
}
