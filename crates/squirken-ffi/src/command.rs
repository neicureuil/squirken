//! What a foreign front end sends (`FfiCommand`, mirroring `controller::Command`)
//! and receives (`FfiEvent`, mirroring `controller::Event`).

use std::path::PathBuf;

use squirken_core::controller::{
    AutoStashTarget, Command, ComposerEdit, ConflictOp, Event, IconChoice, NoticeKind, Prompt, PromptKind,
};
use squirken_core::git::diff::HunkOp;
use squirken_core::git::merge::Pick;
use squirken_core::git::pick::ResetMode;
use squirken_core::git::remote::{Credential, CredentialRequest};

use crate::model::{
    FfiDiffRequest, FfiForgeKind, FfiIdentity, FfiInputValue, FfiMergeMethod, FfiRebaseAction, FfiReviewVerdict, FfiTreeSource, FfiView,
};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiHunkOp {
    Stage,
    Unstage,
    Discard,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiPick {
    Ours,
    Theirs,
    Both,
}

/// The icon `UpdateWorkspace` gives a workspace: a symbol, the stored image `id`, or a new PNG.
#[derive(Debug, Clone, PartialEq, Eq)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiIconChoice {
    Symbol { name: String },
    Image { id: String },
    Upload { png: Vec<u8> },
}

impl From<FfiIconChoice> for IconChoice {
    fn from(icon: FfiIconChoice) -> Self {
        match icon {
            FfiIconChoice::Symbol { name } => IconChoice::Symbol(name),
            FfiIconChoice::Image { id } => IconChoice::Image(id),
            FfiIconChoice::Upload { png } => IconChoice::Upload(png),
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiResetMode {
    Soft,
    Mixed,
    Hard,
}

#[derive(Debug, Clone, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiAutoStashTarget {
    Branch { name: String },
    Commit { oid: String },
}

/// An operation that would conflict (`ConflictsFound`), to run again with `ResolveConflicts`.
#[derive(Debug, Clone, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiConflictOp {
    Merge { rev: String },
    CherryPick { oid: String },
    CherryPickCommits { oids: Vec<String> },
    Revert { oid: String },
    Rebase { autostash: bool },
    ApplyStash { index: u32, oid: String, pop: bool },
}

impl From<FfiConflictOp> for ConflictOp {
    fn from(op: FfiConflictOp) -> Self {
        match op {
            FfiConflictOp::Merge { rev } => ConflictOp::Merge(rev),
            FfiConflictOp::CherryPick { oid } => ConflictOp::CherryPick(oid),
            FfiConflictOp::CherryPickCommits { oids } => ConflictOp::CherryPickCommits(oids),
            FfiConflictOp::Revert { oid } => ConflictOp::Revert(oid),
            FfiConflictOp::Rebase { autostash } => ConflictOp::Rebase { autostash },
            FfiConflictOp::ApplyStash { index, oid, pop } => ConflictOp::ApplyStash { index: index as usize, oid, pop },
        }
    }
}

impl From<ConflictOp> for FfiConflictOp {
    fn from(op: ConflictOp) -> Self {
        match op {
            ConflictOp::Merge(rev) => FfiConflictOp::Merge { rev },
            ConflictOp::CherryPick(oid) => FfiConflictOp::CherryPick { oid },
            ConflictOp::CherryPickCommits(oids) => FfiConflictOp::CherryPickCommits { oids },
            ConflictOp::Revert(oid) => FfiConflictOp::Revert { oid },
            ConflictOp::Rebase { autostash } => FfiConflictOp::Rebase { autostash },
            ConflictOp::ApplyStash { index, oid, pop } => FfiConflictOp::ApplyStash { index: index as u32, oid, pop },
        }
    }
}

#[derive(Debug, Clone)]

pub struct FfiCredentialAnswer {
    /// Ignored for an SSH key passphrase.
    pub username: String,
    /// Password / token, or the SSH key passphrase.
    pub secret: String,
    /// Save it in the OS keychain once the operation succeeds.
    pub remember: bool,
}

/// A domain intent: the whole `controller::Command` vocabulary.
#[derive(Debug, Clone)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiCommand {
    OpenRepo { path: String },
    Refresh,
    WindowFocused { focused: bool },
    PollWorkingTree,

    SelectWorkspace { index: u32 },
    EnterWorkspace { index: u32, repo: Option<String> },
    CreateWorkspace { name: String },
    MoveWorkspace { from: u32, to: u32 },
    UpdateWorkspace { index: u32, name: String, identity: Option<FfiIdentity>, color: Option<u32>, icon: Option<FfiIconChoice> },
    DeleteWorkspace { index: u32 },
    RemoveRepoFromWorkspace { path: String },
    /// `deep`: no depth limit (the "Deep folder scan" setting).
    ScanFolder { path: String, deep: bool },
    RefreshSummaries,
    /// Show / hide the workspace's side-by-side changes (`workspace_changes_since()`).
    ShowWorkspaceChanges { shown: bool },
    FetchAll,
    PullAll,

    LoadMore,
    SelectCommit { oid: String },
    SelectWorkingTree,
    CloseDrawer,
    CheckoutCommit { oid: String },
    SetBranchesHidden { refs: Vec<String>, hidden: bool },
    ToggleSolo { full_ref: String },
    ClearRefFilter,

    SwitchBranch { name: String },
    CheckoutRemote { name: String },
    AutoStash { target: FfiAutoStashTarget },
    CreateBranch { name: String, target: Option<String>, checkout: bool },
    DeleteBranch { name: String },
    CreateTag { name: String, rev: Option<String> },
    DeleteTag { name: String },
    PushTag { name: String },

    CherryPick { oid: String },
    CherryPickCommits { oids: Vec<String> },
    RevertCommit { oid: String },
    ResetTo { oid: String, mode: FfiResetMode },
    PlanRebase { onto: String },
    PlanSquash { oids: Vec<String> },
    RebaseSetAction { index: u32, action: FfiRebaseAction },
    RebaseMove { index: u32, delta: i32 },
    RunRebase { autostash: bool },
    CancelRebase,

    SaveStash { message: String, paths: Vec<String> },
    ApplyStash { index: u32, oid: String, pop: bool },
    DropStash { index: u32, oid: String },

    CreateWorktree { path: String, branch: String, new_from: Option<String>, open: bool },
    RemoveWorktree { name: String, force: bool },
    PruneWorktrees,

    MergeInto { rev: String },
    /// Answers `ConflictsFound`: run `op` again, stopping on its conflicts to resolve them.
    ResolveConflicts { op: FfiConflictOp },
    /// Abandon the operation in progress (`snapshot().ongoing`).
    Abort,
    ShowConflict { path: String },
    ResolveBlock { path: String, block: u32, pick: FfiPick },
    ResolveFile { path: String, pick: FfiPick },
    MarkResolved { path: String },

    Fetch,
    Pull,
    Push,
    /// Answer `ForcePushNeeded` with its branch (`None`: the current one).
    ForcePush { branch: Option<String> },
    PullBranch { name: String },
    PushBranch { name: String },
    Sync,
    AnswerCredentials { answer: Option<FfiCredentialAnswer> },
    CloneRepo { url: String },

    StageFile { path: String },
    UnstageFile { path: String },
    DiscardFile { path: String },
    StageAll,
    UnstageAll,
    ApplyHunk { index: u32, header: String, op: FfiHunkOp },

    ShowDiff { request: FfiDiffRequest },
    CloseDiff,
    StartEdit,
    EditDirty { dirty: bool },
    SaveEdit { text: String },
    CancelEdit,

    /// Show the file browser (`files_list()` / `open_file()`); `None` leaves it.
    BrowseFiles { source: Option<FfiTreeSource> },
    OpenFile { path: String },

    /// Re-list the open pull requests, and the merged and closed ones when `closed`.
    RefreshPulls { closed: bool },
    SelectPull { number: Option<u32> },
    /// Open a pull request from local branch `source` (pushed).
    CreatePull { source: String, target: String, title: String, body: String, draft: bool },
    MergePull { number: u32, method: FfiMergeMethod, delete_branch: bool },
    ClosePull { number: u32 },
    ReviewPull { number: u32, verdict: FfiReviewVerdict, body: String },
    CommentPull { number: u32, body: String },
    CheckoutPull { number: u32 },
    /// Open a pull request's page in the browser.
    OpenPullPage { number: u32 },
    /// Open a link of a pull request's text in the browser.
    OpenLink { url: String },

    /// Re-list the latest runs (and the workflows when `workflows`), and re-read the run shown.
    RefreshActions { workflows: bool },
    /// Show this run's jobs (`None`: none).
    SelectRun { id: Option<i64> },
    /// Run a workflow by hand on a ref of the remote (a branch's name or `refs/tags/<tag>`).
    DispatchWorkflow { workflow: String, reference: String, inputs: Vec<FfiInputValue> },
    /// Run a run again: every job, or only the failed ones.
    RerunRun { id: i64, failed_only: bool },
    CancelRun { id: i64 },

    Commit { message: String },
    SetAmend { on: bool },

    SaveIdentity { identity: FfiIdentity },
    /// Whether fetch / pull drop remote-tracking branches deleted on the remote.
    SetFetchPrune { on: bool },
    /// Add a hosting account (`url`: the Gitea server or the Azure DevOps
    /// organization; unused for GitHub).
    ConnectForge { kind: FfiForgeKind, url: Option<String>, token: String },
    /// List (blank query) or search the repos of the account with this id.
    ForgeSearch { account: String, query: String },
    DisconnectForge { account: String },
    /// Look for a newer release (`interactive: false` stays silent when it fails).
    CheckForUpdates { interactive: bool },
    /// Install the release found (only when `snapshot().update.can_install`).
    InstallUpdate,
    OpenReleasePage,
}

impl FfiCommand {
    /// The command to send. `credential` is the pending question's kind, which
    /// decides how an answer is shaped.
    pub(crate) fn into_command(self, credential: Option<&CredentialRequest>) -> Command {
        use FfiCommand as F;
        match self {
            F::OpenRepo { path } => Command::OpenRepo(PathBuf::from(path)),
            F::Refresh => Command::Refresh,
            F::WindowFocused { focused } => Command::WindowFocused(focused),
            F::PollWorkingTree => Command::PollWorkingTree,
            F::SelectWorkspace { index } => Command::SelectWorkspace(index as usize),
            F::EnterWorkspace { index, repo } => {
                Command::EnterWorkspace { index: index as usize, repo: repo.map(PathBuf::from) }
            }
            F::CreateWorkspace { name } => Command::CreateWorkspace(name),
            F::MoveWorkspace { from, to } => Command::MoveWorkspace { from: from as usize, to: to as usize },
            F::UpdateWorkspace { index, name, identity, color, icon } => Command::UpdateWorkspace {
                index: index as usize,
                name,
                identity: identity.map(Into::into),
                color,
                icon: icon.map(Into::into),
            },
            F::DeleteWorkspace { index } => Command::DeleteWorkspace(index as usize),
            F::RemoveRepoFromWorkspace { path } => Command::RemoveRepoFromWorkspace(PathBuf::from(path)),
            F::ScanFolder { path, deep } => Command::ScanFolder { root: PathBuf::from(path), deep },
            F::RefreshSummaries => Command::RefreshSummaries,
            F::ShowWorkspaceChanges { shown } => Command::ShowWorkspaceChanges(shown),
            F::FetchAll => Command::FetchAll,
            F::PullAll => Command::PullAll,
            F::LoadMore => Command::LoadMore,
            F::SelectCommit { oid } => Command::SelectCommit(oid),
            F::SelectWorkingTree => Command::SelectWorkingTree,
            F::CloseDrawer => Command::CloseDrawer,
            F::CheckoutCommit { oid } => Command::CheckoutCommit(oid),
            F::SetBranchesHidden { refs, hidden } => Command::SetBranchesHidden { refs, hidden },
            F::ToggleSolo { full_ref } => Command::ToggleSolo(full_ref),
            F::ClearRefFilter => Command::ClearRefFilter,
            F::SwitchBranch { name } => Command::SwitchBranch(name),
            F::CheckoutRemote { name } => Command::CheckoutRemote(name),
            F::AutoStash { target } => Command::AutoStash(match target {
                FfiAutoStashTarget::Branch { name } => AutoStashTarget::Branch(name),
                FfiAutoStashTarget::Commit { oid } => AutoStashTarget::Commit(oid),
            }),
            F::CreateBranch { name, target, checkout } => Command::CreateBranch { name, target, checkout },
            F::DeleteBranch { name } => Command::DeleteBranch(name),
            F::CreateTag { name, rev } => Command::CreateTag { name, rev },
            F::DeleteTag { name } => Command::DeleteTag(name),
            F::PushTag { name } => Command::PushTag(name),
            F::CherryPick { oid } => Command::CherryPick(oid),
            F::CherryPickCommits { oids } => Command::CherryPickCommits(oids),
            F::RevertCommit { oid } => Command::RevertCommit(oid),
            F::ResetTo { oid, mode } => Command::ResetTo {
                oid,
                mode: match mode {
                    FfiResetMode::Soft => ResetMode::Soft,
                    FfiResetMode::Mixed => ResetMode::Mixed,
                    FfiResetMode::Hard => ResetMode::Hard,
                },
            },
            F::PlanRebase { onto } => Command::PlanRebase(onto),
            F::PlanSquash { oids } => Command::PlanSquash(oids),
            F::RebaseSetAction { index, action } => Command::RebaseSetAction(index as usize, action.into()),
            F::RebaseMove { index, delta } => Command::RebaseMove(index as usize, delta),
            F::RunRebase { autostash } => Command::RunRebase { autostash },
            F::CancelRebase => Command::CancelRebase,
            F::SaveStash { message, paths } => Command::SaveStash { message, picked: paths.into_iter().collect() },
            F::ApplyStash { index, oid, pop } => Command::ApplyStash { index: index as usize, oid, pop },
            F::DropStash { index, oid } => Command::DropStash { index: index as usize, oid },
            F::CreateWorktree { path, branch, new_from, open } => {
                Command::CreateWorktree { path: PathBuf::from(path), branch, new_from, open }
            }
            F::RemoveWorktree { name, force } => Command::RemoveWorktree { name, force },
            F::PruneWorktrees => Command::PruneWorktrees,
            F::MergeInto { rev } => Command::MergeInto(rev),
            F::ResolveConflicts { op } => Command::ResolveConflicts(op.into()),
            F::Abort => Command::Abort,
            F::ShowConflict { path } => Command::ShowConflict(path),
            F::ResolveBlock { path, block, pick } => {
                Command::ResolveBlock { path, n: block as usize, pick: pick.into() }
            }
            F::ResolveFile { path, pick } => Command::ResolveFile { path, pick: pick.into() },
            F::MarkResolved { path } => Command::MarkResolved(path),
            F::Fetch => Command::Fetch,
            F::Pull => Command::Pull,
            F::Push => Command::Push,
            F::ForcePush { branch } => Command::ForcePush(branch),
            F::PullBranch { name } => Command::PullBranch(name),
            F::PushBranch { name } => Command::PushBranch(name),
            F::Sync => Command::Sync,
            F::AnswerCredentials { answer } => Command::AnswerCredentials(answer.map(|a| {
                let credential = match credential {
                    Some(CredentialRequest::SshPassphrase { .. }) => Credential::Passphrase(a.secret),
                    _ => Credential::UserPass { username: a.username.trim().to_string(), password: a.secret },
                };
                (credential, a.remember)
            })),
            F::CloneRepo { url } => Command::CloneRepo(url),
            F::StageFile { path } => Command::StageFile(path),
            F::UnstageFile { path } => Command::UnstageFile(path),
            F::DiscardFile { path } => Command::DiscardFile(path),
            F::StageAll => Command::StageAll,
            F::UnstageAll => Command::UnstageAll,
            F::ApplyHunk { index, header, op } => Command::ApplyHunk {
                index: index as usize,
                header,
                op: match op {
                    FfiHunkOp::Stage => HunkOp::Stage,
                    FfiHunkOp::Unstage => HunkOp::Unstage,
                    FfiHunkOp::Discard => HunkOp::Discard,
                },
            },
            F::ShowDiff { request } => Command::ShowDiff(request.into()),
            F::CloseDiff => Command::CloseDiff,
            F::StartEdit => Command::StartEdit,
            F::EditDirty { dirty } => Command::EditDirty(dirty),
            F::SaveEdit { text } => Command::SaveEdit(text),
            F::CancelEdit => Command::CancelEdit,
            F::BrowseFiles { source } => Command::BrowseFiles(source.map(Into::into)),
            F::OpenFile { path } => Command::OpenFile(path),
            F::RefreshPulls { closed } => Command::RefreshPulls { closed },
            F::SelectPull { number } => Command::SelectPull(number.map(u64::from)),
            F::CreatePull { source, target, title, body, draft } => {
                Command::CreatePull { source, target, title, body, draft }
            }
            F::MergePull { number, method, delete_branch } => {
                Command::MergePull { number: number.into(), method: method.into(), delete_branch }
            }
            F::ClosePull { number } => Command::ClosePull(number.into()),
            F::ReviewPull { number, verdict, body } => {
                Command::ReviewPull { number: number.into(), verdict: verdict.into(), body }
            }
            F::CommentPull { number, body } => Command::CommentPull { number: number.into(), body },
            F::CheckoutPull { number } => Command::CheckoutPull(number.into()),
            F::OpenPullPage { number } => Command::OpenPullPage(number.into()),
            F::OpenLink { url } => Command::OpenLink(url),
            F::RefreshActions { workflows } => Command::RefreshActions { workflows },
            F::SelectRun { id } => Command::SelectRun(id.map(|id| id as u64)),
            F::DispatchWorkflow { workflow, reference, inputs } => Command::DispatchWorkflow {
                workflow,
                reference,
                inputs: inputs.into_iter().map(|i| (i.name, i.value)).collect(),
            },
            F::RerunRun { id, failed_only } => Command::RerunRun { id: id as u64, failed_only },
            F::CancelRun { id } => Command::CancelRun(id as u64),
            F::Commit { message } => Command::Commit(message),
            F::SetAmend { on } => Command::SetAmend(on),
            F::SaveIdentity { identity } => Command::SaveIdentity(identity.into()),
            F::SetFetchPrune { on } => Command::SetFetchPrune(on),
            F::ConnectForge { kind, url, token } => Command::ConnectForge { kind: kind.into(), url, token },
            F::ForgeSearch { account, query } => Command::ForgeSearch { account, query },
            F::DisconnectForge { account } => Command::DisconnectForge(account),
            F::CheckForUpdates { interactive } => Command::CheckForUpdates { interactive },
            F::InstallUpdate => Command::InstallUpdate,
            F::OpenReleasePage => Command::OpenReleasePage,
        }
    }
}

impl From<FfiPick> for Pick {
    fn from(p: FfiPick) -> Self {
        match p {
            FfiPick::Ours => Pick::Ours,
            FfiPick::Theirs => Pick::Theirs,
            FfiPick::Both => Pick::Both,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiNoticeKind {
    Success,
    Info,
    Error,
}

/// Something the front end shows or does after an update.
#[derive(Debug, Clone)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiEvent {
    Notify { kind: FfiNoticeKind, text: String },
    /// Bring this screen up.
    Navigate { view: FfiView },
    /// A different repository opened: reset scroll positions.
    RepoSwitched,
    RepoClosed,
    /// `SelectWorkspace` ran (`changed`: it wasn't already active).
    WorkspaceSelected { changed: bool },
    /// Git config names this identity (prefill the settings form).
    IdentityDetected { identity: FfiIdentity },
    /// Fill the commit message with `text` if it's empty.
    ComposerPrefill { text: String },
    /// Empty the commit message if it still reads `text`.
    ComposerClearIf { text: String },
    ComposerClear,
    /// Local changes block a checkout → `AutoStash { target }`.
    AutoStashNeeded { target: FfiAutoStashTarget },
    /// The push was rejected as non-fast-forward → `ForcePush`.
    ForcePushNeeded { branch: Option<String> },
    /// A transport is paused for credentials → `AnswerCredentials`.
    CredentialsNeeded { target: String, ssh: bool, username: Option<String> },
    /// The transport that asked for credentials ended (or asked again): close
    /// the credentials sheet if it is still open — no answer is expected.
    CredentialsClosed,
    /// `snapshot().rebase` holds a plan to edit → `RunRebase` / `CancelRebase`.
    RebaseEditorOpened,
    RebaseEditorClosed,
    /// `op` would conflict in `files` files, nothing changed yet → `ResolveConflicts { op }`.
    ConflictsFound { op: FfiConflictOp, files: u32 },
    /// A hosting account was added; carries its id.
    ForgeConnected { account: String },
    /// A newer release was found (`snapshot().update.release`).
    UpdateAvailable,
    /// The update is installed: quit, the new app opens once this process exits.
    Relaunch,
}

pub(crate) fn ffi_event(event: Event) -> FfiEvent {
    match event {
        Event::Notify(kind, text) => FfiEvent::Notify {
            kind: match kind {
                NoticeKind::Success => FfiNoticeKind::Success,
                NoticeKind::Info => FfiNoticeKind::Info,
                NoticeKind::Error => FfiNoticeKind::Error,
            },
            text,
        },
        Event::Navigate(view) => FfiEvent::Navigate { view: view.into() },
        Event::RepoSwitched => FfiEvent::RepoSwitched,
        Event::RepoClosed => FfiEvent::RepoClosed,
        Event::WorkspaceSelected { changed } => FfiEvent::WorkspaceSelected { changed },
        Event::IdentityDetected(identity) => FfiEvent::IdentityDetected { identity: (&identity).into() },
        Event::Composer(ComposerEdit::Prefill(text)) => FfiEvent::ComposerPrefill { text },
        Event::Composer(ComposerEdit::ClearIf(text)) => FfiEvent::ComposerClearIf { text },
        Event::Composer(ComposerEdit::Clear) => FfiEvent::ComposerClear,
        Event::Prompt(Prompt::AutoStash(target)) => FfiEvent::AutoStashNeeded {
            target: match target {
                AutoStashTarget::Branch(name) => FfiAutoStashTarget::Branch { name },
                AutoStashTarget::Commit(oid) => FfiAutoStashTarget::Commit { oid },
            },
        },
        Event::Prompt(Prompt::ForcePush { branch }) => FfiEvent::ForcePushNeeded { branch },
        Event::Prompt(Prompt::Credentials(request)) => match request {
            CredentialRequest::UserPass { url, username } => {
                FfiEvent::CredentialsNeeded { target: url, ssh: false, username }
            }
            CredentialRequest::SshPassphrase { key } => FfiEvent::CredentialsNeeded {
                target: key.display().to_string(),
                ssh: true,
                username: None,
            },
        },
        Event::Prompt(Prompt::RebaseEditor) => FfiEvent::RebaseEditorOpened,
        Event::Prompt(Prompt::Conflicts { op, files }) => FfiEvent::ConflictsFound { op: op.into(), files: files as u32 },
        Event::PromptClosed(PromptKind::RebaseEditor) => FfiEvent::RebaseEditorClosed,
        Event::PromptClosed(PromptKind::Credentials) => FfiEvent::CredentialsClosed,
        Event::ForgeConnected(account) => FfiEvent::ForgeConnected { account },
        Event::UpdateAvailable => FfiEvent::UpdateAvailable,
        Event::Relaunch => FfiEvent::Relaunch,
    }
}
