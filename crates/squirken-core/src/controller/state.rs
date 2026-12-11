//! What the controller knows: the domain state a front end reads to draw
//! (`State`), and the value types it is made of.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use crate::actions::{RunDetail, Support, Workflow, WorkflowRun};
use crate::forge::{ForgeAccount, ForgeKind, RepoEntry, RepoSlug};
use crate::git::branch::{BranchInfo, BranchKind};
use crate::git::commit::CommitDetails;
use crate::git::diff::{DiffRow, FileDiff, ImageKind};
use crate::git::graph::{CommitGraph, RefFilter};
use crate::git::repo::{Identity, RepoInfo};
use crate::git::status::WorkingStatus;
use crate::git::summary::RepoSummary;
use crate::git::{self};
use crate::pulls::{PullDetail, PullRequest};
use crate::settings::{Settings, Workspace};

/// What the details panel and diff source key off.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Selection {
    None,
    WorkingTree,
    Commit(String),
}

/// The top-level screens. The controller only *suggests* one (`Event::Navigate`)
/// after an action that lands somewhere; which one is shown is the UI's call.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum View {
    /// Every repository of the active workspace at a glance.
    Overview,
    /// The open repository's commit graph, with a details drawer.
    History,
    /// The open repository's working tree: file list, diff, commit composer.
    Changes,
    /// The open repository's files at a commit or in the working tree, read-only.
    Files,
    /// The open repository's pull requests on its forge.
    PullRequests,
    /// The open repository's CI workflows and runs on its forge.
    Actions,
}

/// A fetch/pull fanned out over the workspace's repositories.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BulkKind {
    Fetch,
    Pull,
}

/// Progress of an in-flight bulk operation.
#[derive(Debug, Clone)]
pub struct BulkOp {
    pub kind: BulkKind,
    pub pending: usize,
    pub done: usize,
    pub failures: Vec<String>,
}

/// What the diff view is showing.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum DiffRequest {
    Unstaged(String),
    Staged(String),
    Commit { oid: String, path: String },
}

impl DiffRequest {
    pub fn path(&self) -> &str {
        match self {
            DiffRequest::Unstaged(p) | DiffRequest::Staged(p) => p,
            DiffRequest::Commit { path, .. } => path,
        }
    }
}

/// One side of an image diff: the raw file plus what a caption shows.
#[derive(Debug, Clone, PartialEq)]
pub struct ImageVersion {
    pub data: Arc<[u8]>,
    /// Pixel size, when the format can report it (raster images).
    pub dims: Option<(u32, u32)>,
}

/// Both sides of a diffed image; `None` where the file doesn't exist (added /
/// deleted).
#[derive(Debug, Clone, PartialEq)]
pub struct ImageDiff {
    pub kind: ImageKind,
    pub old: Option<ImageVersion>,
    pub new: Option<ImageVersion>,
}

/// An unstaged file open for editing. The text buffer itself belongs to the
/// UI, which reports whether it differs from `file.on_disk` (`EditDirty`).
#[derive(Debug, Clone)]
pub struct EditSession {
    pub file: git::workfile::EditableFile,
    pub dirty: bool,
    pub saving: bool,
}

/// A file shown by the file browser, highlighted when its language is known.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct OpenFile {
    pub path: String,
    pub content: git::tree::FileContent,
    pub spans: Option<crate::syntax::FileSpans>,
}

/// The file browser: which version it shows, its files and the one open.
#[derive(Debug, Clone)]
pub struct FileBrowser {
    pub source: git::tree::TreeSource,
    /// Every file path, sorted (`Arc`: taken out of the lock cheaply).
    pub paths: Arc<Vec<String>>,
    pub open: Option<Arc<OpenFile>>,
}

/// The open repository's pull requests, read from the connected account its remote lives on.
#[derive(Debug, Clone)]
pub struct Pulls {
    pub account: ForgeAccount,
    pub slug: RepoSlug,
    /// The remote the account was matched from.
    pub remote: String,
    /// Open and draft ones, most recently updated first (`Arc`: taken out of the lock cheaply).
    pub open: Arc<Vec<PullRequest>>,
    /// Merged and closed ones, once asked for (`RefreshPulls { closed: true }`).
    pub closed: Option<Arc<Vec<PullRequest>>>,
    /// Listings running (open and closed ones can run together).
    pub listings: u32,
    /// The pull request shown in detail, and its detail once loaded.
    pub selected: Option<u64>,
    pub detail: Option<Arc<PullDetail>>,
    /// An action (open, merge, review…) is running.
    pub acting: bool,
}

impl Pulls {
    pub fn is_loading(&self) -> bool {
        self.listings > 0
    }

    /// The listed pull request with this number.
    pub fn find(&self, number: u64) -> Option<&PullRequest> {
        self.open.iter().chain(self.closed.iter().flat_map(|c| c.iter())).find(|p| p.number == number)
    }
}

/// The open repository's CI workflows and runs, on the account its pull requests are read from.
#[derive(Debug, Clone)]
pub struct Actions {
    /// What the forge can do to a run.
    pub support: Support,
    /// Active workflows (`Arc`: taken out of the lock cheaply).
    pub workflows: Arc<Vec<Workflow>>,
    /// The latest runs, newest first.
    pub runs: Arc<Vec<WorkflowRun>>,
    /// Listings running (workflows and runs run together).
    pub listings: u32,
    /// The run shown in detail, and its jobs once loaded.
    pub selected: Option<u64>,
    pub detail: Option<Arc<RunDetail>>,
    /// An action (run, re-run, cancel) is running.
    pub acting: bool,
}

impl Actions {
    pub fn new(kind: ForgeKind) -> Self {
        Actions {
            support: crate::actions::support(kind),
            workflows: Default::default(),
            runs: Default::default(),
            listings: 0,
            selected: None,
            detail: None,
            acting: false,
        }
    }

    pub fn is_loading(&self) -> bool {
        self.listings > 0
    }
}

/// The graph a load compares its new one with, and its `graph_rev`.
pub(crate) type GraphBase = (Arc<CommitGraph>, u64);

/// A graph built off the UI thread, already compared with the one it replaces (see `State::set_graph`).
#[derive(Debug, Clone)]
pub struct NewGraph {
    pub graph: CommitGraph,
    /// The `graph_rev` of the graph it was compared with.
    pub base_rev: u64,
    /// Leading rows unchanged from that graph; `None`: identical (same nodes, lanes and `has_more`).
    pub prefix: Option<usize>,
}

impl NewGraph {
    /// Compare `graph` with `base`; a row whose parent appeared, vanished or moved (a parent link carries its row) ends the prefix.
    pub(crate) fn compare(graph: CommitGraph, (base, base_rev): &GraphBase) -> Self {
        let old = &**base;
        if old.nodes == graph.nodes && old.lane_count == graph.lane_count && old.has_more == graph.has_more {
            return NewGraph { graph, base_rev: *base_rev, prefix: None };
        }
        let same = old.nodes.iter().zip(&graph.nodes).take_while(|(a, b)| a == b).count();
        let prefix = if same == 0 {
            0
        } else {
            fn rows(g: &CommitGraph) -> HashMap<&str, usize> {
                g.nodes.iter().map(|n| (n.oid.as_str(), n.row)).collect()
            }
            let (old_rows, new_rows) = (rows(old), rows(&graph));
            old.nodes[..same]
                .iter()
                .take_while(|n| n.parents.iter().all(|p| old_rows.get(p.oid.as_str()) == new_rows.get(p.oid.as_str())))
                .count()
        };
        NewGraph { graph, base_rev: *base_rev, prefix: Some(prefix) }
    }
}

/// Live transfer progress for the status line.
#[derive(Debug, Clone, Default)]
pub struct Transfer {
    pub label: String,
    pub detail: String,
    pub fraction: f32,
    pub indeterminate: bool,
}

/// Where the self-update stands.
#[derive(Debug, Clone, PartialEq)]
pub enum UpdateState {
    Idle,
    Checking,
    UpToDate,
    /// `State::update_release` is newer than this app.
    Available,
    /// Downloaded fraction, 0 to 1.
    Downloading(f32),
    Installing,
    Failed(String),
}

impl UpdateState {
    /// A check, download or install is running.
    pub fn is_busy(&self) -> bool {
        matches!(self, UpdateState::Checking | UpdateState::Downloading(_) | UpdateState::Installing)
    }
}

/// Everything a front end reads. Mutated only by `Core::update`.
#[derive(Debug)]
pub struct State {
    pub settings: Settings,

    // Workspace overview: per-repo summaries keyed by the workspace's path,
    // and any fan-out fetch/pull in flight.
    pub summaries: HashMap<PathBuf, Result<RepoSummary, String>>,
    pub bulk: Option<BulkOp>,
    /// Each workspace repository's changes in progress, read only while the
    /// side-by-side changes view is shown (`changes_shown`).
    /// Each value is shared (`Arc`) so a front end can take the map's
    /// contents out of the lock cheaply and build its records outside it.
    pub changes: HashMap<PathBuf, Arc<Result<git::changes::RepoChanges, String>>>,
    pub changes_shown: bool,
    /// Per repository, the `changes_rev` its entry of `changes` last changed at (see `changes_since`).
    pub(crate) changes_revs: HashMap<PathBuf, u64>,
    /// The `changes_rev` an entry last left `changes` at.
    pub(crate) changes_dropped: u64,

    // Open repository.
    pub repo_path: Option<PathBuf>,
    pub repo_info: Option<RepoInfo>,
    /// Effective commit identity: the active workspace's override, else the
    /// open repo's git config, else the saved default (see `refresh_identity`).
    pub identity: Identity,
    pub branches: Vec<BranchInfo>,
    pub status: WorkingStatus,
    /// Shared (`Arc`): a front end clones the handle under the lock and
    /// builds its records from it outside. Replaced only through `set_graph`.
    pub graph: Arc<CommitGraph>,
    /// How many commits the graph lays out; grows with `LoadMore`.
    pub graph_limit: usize,
    /// All tags (name → commit oid), sorted by name.
    pub tags: Vec<(String, String)>,
    /// The stash stack, newest first.
    pub stashes: Vec<git::stash::StashEntry>,
    /// Every worktree, the main one first.
    pub worktrees: Vec<git::worktrees::WorktreeInfo>,
    /// The operation in progress, if any (conflicts left, prepared message).
    pub ongoing: Option<git::merge::Ongoing>,
    /// The conflicted file shown in the diff pane, parsed into blocks.
    pub conflict: Option<git::merge::ConflictFile>,

    // Selection & details.
    pub selection: Selection,
    pub commit_details: Option<CommitDetails>,

    // Diff (shown in the history drawer or the changes view).
    pub diff_request: Option<DiffRequest>,
    /// The diff's parts are shared (`Arc`, image bytes included) so a front end builds its records outside the lock.
    pub diff_file: Option<Arc<FileDiff>>,
    pub diff_rows: Arc<Vec<DiffRow>>,
    pub diff_image: Option<ImageDiff>,
    pub diff_highlight: Option<Arc<crate::syntax::DiffHighlight>>,
    pub edit: Option<EditSession>,

    /// The file browser, while it is shown (`BrowseFiles(Some)` → `BrowseFiles(None)`).
    pub files: Option<FileBrowser>,

    /// The open repository's pull requests (`None`: its remote is on no connected account).
    pub pulls: Option<Pulls>,
    /// The open repository's CI workflows and runs (`None` with `pulls`).
    pub actions: Option<Actions>,

    // Commit composer: "Amend last commit" ticked, and HEAD as read for it.
    pub amend: bool,
    pub amend_base: Option<git::commit::AmendBase>,

    // Interactive rebase being edited, and whether it's running.
    pub rebase: Option<git::rebase::RebasePlan>,
    pub rebase_running: bool,

    // Work in progress: a transport (one at a time) and the status line.
    pub transfer: Option<Transfer>,
    pub busy: Option<String>,

    // Hosting integrations.
    /// Connected accounts, mirroring `settings.forge_accounts`.
    pub forges: Vec<ForgeConn>,
    /// A token is being verified (the "add an account" form).
    pub forge_connecting: bool,

    // Self-update.
    pub update: UpdateState,
    /// The newer release found by the last check.
    pub update_release: Option<crate::update::Release>,
    /// The `.app` an update can replace in place (`None`: only the release page is offered).
    pub update_app: Option<PathBuf>,

    /// Whether the window has focus (a regained focus reloads).
    pub window_focused: bool,
    /// False once the filesystem watcher failed: the UI polls instead.
    pub watcher_ok: bool,

    /// Bumped by every `update`, so a front end can tell anything changed.
    pub revision: u64,
    /// Bumped whenever the graph's nodes change (not the WIP row's file
    /// count, which is `status`): front ends caching rendered graph geometry
    /// drop it then.
    pub graph_rev: u64,
    /// Bumped whenever the diff on screen is replaced or cleared, for front
    /// ends caching per-diff resources (decoded image handles).
    pub diff_rev: u64,
    /// Bumped whenever `branches`, `tags`, `stashes` or `worktrees` are replaced, so a
    /// front end re-reads those lists only then (they can be thousands long).
    pub refs_rev: u64,
    /// Bumped whenever `status` (staged / unstaged files) changes.
    pub status_rev: u64,
    /// Bumped whenever `commit_details` is set or cleared.
    pub details_rev: u64,
    /// Bumped whenever `changes` (the workspace's changes in progress) changes.
    pub changes_rev: u64,
    /// Bumped whenever the file browser's source or file list changes.
    pub files_rev: u64,
    /// Bumped whenever the file open in the file browser changes.
    pub file_rev: u64,
    /// Bumped whenever `pulls` changes, its detail aside.
    pub pulls_rev: u64,
    /// Bumped whenever the pull request shown in detail (or its detail) changes.
    pub pull_rev: u64,
    /// Bumped whenever `actions` changes, its detail aside.
    pub actions_rev: u64,
    /// Bumped whenever the run shown in detail (or its jobs) changes.
    pub run_rev: u64,
    /// `(graph_rev, rows)`: when the graph became revision `graph_rev`, its
    /// first `rows` nodes were identical to the previous revision's (see
    /// `graph_changed_from`).
    pub graph_prefix: (u64, usize),
    /// The open repository's canonical path: the key of its ref filter,
    /// computed once when it opens rather than on every `ref_filter()`.
    pub(crate) repo_key: Option<PathBuf>,
}

impl State {
    /// The graph as it stands, for a load to compare its new one with off the UI thread (`NewGraph::compare`).
    pub(crate) fn graph_base(&self) -> GraphBase {
        (self.graph.clone(), self.graph_rev)
    }

    /// Replace the graph (bumping `graph_rev`, keeping its unchanged prefix in `graph_prefix`) unless identical; returns whether it changed.
    pub(crate) fn set_graph(&mut self, new: NewGraph) -> bool {
        let prefix = match new.prefix {
            // Compared with a graph replaced since: keep no row.
            _ if new.base_rev != self.graph_rev => 0,
            None => return false,
            Some(prefix) => prefix,
        };
        self.graph = Arc::new(new.graph);
        self.graph_rev += 1;
        self.graph_prefix = (self.graph_rev, prefix);
        true
    }

    /// Drop the graph (a closed repository).
    pub(crate) fn clear_graph(&mut self) {
        let empty = NewGraph { graph: CommitGraph::default(), base_rev: self.graph_rev, prefix: Some(0) };
        self.set_graph(empty);
    }

    /// The rows of the graph a front end holding revision `known_rev` must
    /// re-read: from the unchanged prefix when `known_rev` is the revision
    /// just before this one, else all of them (from 0).
    pub fn graph_changed_from(&self, known_rev: u64) -> usize {
        match self.graph_prefix {
            (rev, prefix) if rev == self.graph_rev && known_rev + 1 == rev => prefix,
            _ => 0,
        }
    }

    /// `branches` / `tags` / `stashes` / `worktrees` were replaced (see `refs_rev`).
    pub(crate) fn touch_refs(&mut self) {
        self.refs_rev += 1;
    }

    /// `status` changed (see `status_rev`).
    pub(crate) fn touch_status(&mut self) {
        self.status_rev += 1;
    }

    /// Set one repository's changes (see `changes_rev`); the same ones change nothing.
    pub(crate) fn set_changes(&mut self, path: PathBuf, changes: Result<git::changes::RepoChanges, String>) {
        if self.changes.get(&path).map(|c| &**c) == Some(&changes) {
            return;
        }
        self.changes_rev += 1;
        self.changes_revs.insert(path.clone(), self.changes_rev);
        self.changes.insert(path, Arc::new(changes));
    }

    /// Re-send one repository's changes: its column shows the summary's branch too.
    pub(crate) fn touch_changes(&mut self, path: &Path) {
        if self.changes.contains_key(path) {
            self.changes_rev += 1;
            self.changes_revs.insert(path.to_path_buf(), self.changes_rev);
        }
    }

    /// Bumps `changes_dropped`: a front end then re-reads them all.
    pub(crate) fn remove_changes(&mut self, path: &Path) {
        if self.changes.remove(path).is_some() {
            self.changes_revs.remove(path);
            self.changes_rev += 1;
            self.changes_dropped = self.changes_rev;
        }
    }

    pub(crate) fn clear_changes(&mut self) {
        self.changes.clear();
        self.changes_revs.clear();
        self.changes_rev += 1;
        self.changes_dropped = self.changes_rev;
    }

    /// The repositories whose changes a front end holding `changes_rev` `known_rev` must re-read; `None`: all of them, some having left `changes` since.
    pub fn changes_since(&self, known_rev: u64) -> Option<Vec<&Path>> {
        let changed = self.changes_revs.iter().filter(|(_, rev)| **rev > known_rev).map(|(path, _)| path.as_path());
        (known_rev >= self.changes_dropped).then(|| changed.collect())
    }

    /// Replace the selected commit's details (see `details_rev`).
    pub(crate) fn set_details(&mut self, details: Option<CommitDetails>) {
        self.commit_details = details;
        self.details_rev += 1;
    }
}

impl State {
    /// The active workspace (always present after `ensure_workspace`).
    pub fn workspace(&self) -> Option<&Workspace> {
        self.settings.active()
    }

    /// The checked-out local branch, if any.
    pub fn head_branch(&self) -> Option<&BranchInfo> {
        self.branches
            .iter()
            .find(|b| b.is_head && b.kind == BranchKind::Local)
    }

    pub(crate) fn ref_filter_for(&self, path: &Path) -> RefFilter {
        let key = crate::git::canonical(path);
        self.settings.ref_filters.get(&key).cloned().unwrap_or_default()
    }

    /// The open repository's graph branch filter.
    pub fn ref_filter(&self) -> RefFilter {
        match (&self.repo_key, &self.repo_path) {
            (Some(key), _) => self.settings.ref_filters.get(key).cloned().unwrap_or_default(),
            (None, Some(path)) => self.ref_filter_for(path),
            (None, None) => RefFilter::default(),
        }
    }

    pub fn is_conflicted(&self, rel: &str) -> bool {
        self.status
            .unstaged
            .iter()
            .any(|e| e.path == rel && e.change == git::ChangeKind::Conflicted)
    }

    /// Every changed path once, sorted, with its change (the working-tree side wins).
    pub fn stashable_paths(&self) -> Vec<(String, git::ChangeKind)> {
        let mut out: std::collections::BTreeMap<String, git::ChangeKind> = Default::default();
        for e in &self.status.staged {
            out.insert(e.path.clone(), e.change);
        }
        for e in &self.status.unstaged {
            out.insert(e.path.clone(), e.change);
        }
        out.into_iter().collect()
    }

    /// Whether "Pull all" should include the repo at `path`.
    pub fn pullable(&self, path: &Path) -> bool {
        matches!(
            self.summaries.get(path),
            Some(Ok(s)) if s.behind > 0 && s.ahead == 0 && s.changes == 0 && !s.is_blocked()
        )
    }
}

/// A repository's folder name, for lists and messages.
pub fn repo_display_name(path: &Path) -> String {
    path.file_name()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_else(|| path.display().to_string())
}

/// A connected hosting account and the repositories last listed from it.
#[derive(Debug, Clone)]
pub struct ForgeConn {
    pub account: ForgeAccount,
    pub repos: Vec<RepoEntry>,
    /// A listing or search is running.
    pub busy: bool,
}

impl ForgeConn {
    pub fn new(account: ForgeAccount) -> Self {
        ForgeConn { account, repos: Vec::new(), busy: false }
    }
}

impl State {
    /// The connected account with this id.
    pub fn forge(&self, id: &str) -> Option<&ForgeConn> {
        self.forges.iter().find(|f| f.account.id() == id)
    }
}
