//! The records a foreign front end reads: mirrors of the core's state, built
//! from it on demand (`snapshot`, `graph`, `diff`).

use std::path::Path;
use std::sync::Arc;

use squirken_core::actions::{InputKind, RunDetail, Workflow, WorkflowRun};
use squirken_core::controller::{
    Actions, BulkKind, DiffRequest, ForgeConn, ImageDiff, ImageVersion, OpenFile, Pulls, Selection, State, Transfer, UpdateState,
    View,
};
use squirken_core::forge::{ForgeKind, RepoEntry};
use squirken_core::pulls::{
    CheckState, MergeMethod, PullCheck, PullComment, PullCommit, PullDetail, PullFile, PullRequest, PullReview, PullState,
    ReviewVerdict,
};
use squirken_core::git::diff::{DiffHunk, DiffLineKind, DiffRow, FileDiff, ImageKind};
use squirken_core::git::graph::{CommitGraph, GraphNode};
use squirken_core::git::merge::{ConflictFile, Operation, Region};
use squirken_core::git::rebase::{RebaseAction, RebasePlan};
use squirken_core::git::repo::Identity;
use squirken_core::git::summary::RepoSummary;
use squirken_core::git::tree::{FileContent, TreeSource};
use squirken_core::git::{self, ChangeKind, RefKind};
use squirken_core::settings::{Settings, WorkspaceIcon};
use squirken_core::syntax::{DiffHighlight, FileSpans, Span, Token};

fn path_str(p: &Path) -> String {
    p.display().to_string()
}

// --- small enums ------------------------------------------------------------

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiView {
    Overview,
    History,
    Changes,
    Files,
    PullRequests,
    Actions,
}

impl From<View> for FfiView {
    fn from(v: View) -> Self {
        match v {
            View::Overview => FfiView::Overview,
            View::History => FfiView::History,
            View::Changes => FfiView::Changes,
            View::Files => FfiView::Files,
            View::PullRequests => FfiView::PullRequests,
            View::Actions => FfiView::Actions,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiChangeKind {
    Added,
    Modified,
    Deleted,
    Renamed,
    Typechange,
    Conflicted,
    Untracked,
}

impl From<ChangeKind> for FfiChangeKind {
    fn from(c: ChangeKind) -> Self {
        match c {
            ChangeKind::Added => FfiChangeKind::Added,
            ChangeKind::Modified => FfiChangeKind::Modified,
            ChangeKind::Deleted => FfiChangeKind::Deleted,
            ChangeKind::Renamed => FfiChangeKind::Renamed,
            ChangeKind::Typechange => FfiChangeKind::Typechange,
            ChangeKind::Conflicted => FfiChangeKind::Conflicted,
            ChangeKind::Untracked => FfiChangeKind::Untracked,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiRefKind {
    Head,
    LocalBranch,
    RemoteBranch,
    Tag,
}

impl From<RefKind> for FfiRefKind {
    fn from(k: RefKind) -> Self {
        match k {
            RefKind::Head => FfiRefKind::Head,
            RefKind::LocalBranch => FfiRefKind::LocalBranch,
            RefKind::RemoteBranch => FfiRefKind::RemoteBranch,
            RefKind::Tag => FfiRefKind::Tag,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiBranchKind {
    Local,
    Remote,
}

/// A diff the UI asks for / is showing.
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiDiffRequest {
    Unstaged { path: String },
    Staged { path: String },
    Commit { oid: String, path: String },
}

impl From<&DiffRequest> for FfiDiffRequest {
    fn from(r: &DiffRequest) -> Self {
        match r {
            DiffRequest::Unstaged(path) => FfiDiffRequest::Unstaged { path: path.clone() },
            DiffRequest::Staged(path) => FfiDiffRequest::Staged { path: path.clone() },
            DiffRequest::Commit { oid, path } => FfiDiffRequest::Commit { oid: oid.clone(), path: path.clone() },
        }
    }
}

impl From<FfiDiffRequest> for DiffRequest {
    fn from(r: FfiDiffRequest) -> Self {
        match r {
            FfiDiffRequest::Unstaged { path } => DiffRequest::Unstaged(path),
            FfiDiffRequest::Staged { path } => DiffRequest::Staged(path),
            FfiDiffRequest::Commit { oid, path } => DiffRequest::Commit { oid, path },
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiSelection {
    None,
    WorkingTree,
    Commit { oid: String },
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]

pub struct FfiIdentity {
    pub name: String,
    pub email: String,
}

impl From<&Identity> for FfiIdentity {
    fn from(i: &Identity) -> Self {
        FfiIdentity { name: i.name.clone(), email: i.email.clone() }
    }
}

impl From<FfiIdentity> for Identity {
    fn from(i: FfiIdentity) -> Self {
        Identity { name: i.name, email: i.email }
    }
}

// --- graph ------------------------------------------------------------------

#[derive(Debug, Clone)]

pub struct FfiRefLabel {
    pub name: String,
    pub kind: FfiRefKind,
    /// A same-named remote branch sits on this commit too.
    pub synced: bool,
}

/// An edge from a commit's dot down to one of its parents.
#[derive(Debug, Clone)]
pub struct FfiParentLink {
    /// The parent's row, or `None` when it is beyond the loaded page (the
    /// edge runs off the bottom). Rows, not oids: no string per edge, and no
    /// oid → row lookup on the front end.
    pub row: Option<u32>,
    pub from_col: u32,
    pub to_col: u32,
    /// Lane index: `lane_colors()[color % count]`.
    pub color: u32,
}

/// A commit author, shared by every node they wrote (`FfiGraphNode::author`).
#[derive(Debug, Clone)]
pub struct FfiAuthor {
    pub name: String,
    pub email: String,
}

/// One row of the graph. Lean on purpose — it is copied for every commit
/// loaded: the short SHA is `oid`'s first 7 characters, the author an index
/// into the graph's `authors`.
#[derive(Debug, Clone)]
pub struct FfiGraphNode {
    pub oid: String,
    pub summary: String,
    /// Index into `FfiGraphPage::authors`.
    pub author: u32,
    /// Commit time, seconds since the Unix epoch.
    pub time: i64,
    pub column: u32,
    pub row: u32,
    pub parents: Vec<FfiParentLink>,
    pub refs: Vec<FfiRefLabel>,
    pub is_merge: bool,
    /// The synthetic "uncommitted changes" row.
    pub is_wip: bool,
}

/// The rows of the graph from `start` on (`SquirkenCore::graph_since`): a
/// front end holding the graph at revision `rev - 1` keeps its rows before
/// `start` and replaces the rest with `nodes`; `start == 0` is the whole
/// graph. `authors` is always the full table (it only grows by appending).
#[derive(Debug, Clone)]
pub struct FfiGraphPage {
    /// The graph revision these rows belong to.
    pub rev: u64,
    pub start: u32,
    pub nodes: Vec<FfiGraphNode>,
    pub authors: Vec<FfiAuthor>,
    pub lane_count: u32,
    pub has_more: bool,
}

/// The graph (revision `rev`) from `start` on (see `FfiGraphPage`). Runs
/// outside the core lock, on a shared handle of the graph.
pub(crate) fn graph_page(g: &CommitGraph, rev: u64, start: usize) -> FfiGraphPage {
    let nodes = &g.nodes;
    // Rows by oid, for the parent links (computed once for the whole graph).
    let row_of: std::collections::HashMap<&str, u32> =
        nodes.iter().map(|n| (n.oid.as_str(), n.row as u32)).collect();
    // Authors in order of first appearance, so the table of a longer graph
    // extends the shorter one's and indices already sent stay valid.
    let mut authors = Vec::new();
    let mut author_of = std::collections::HashMap::<(&str, &str), u32>::new();
    let mut out = Vec::with_capacity(nodes.len().saturating_sub(start));
    for (i, n) in nodes.iter().enumerate() {
        let author = *author_of.entry((n.author_name.as_str(), n.author_email.as_str())).or_insert_with(|| {
            authors.push(FfiAuthor { name: n.author_name.clone(), email: n.author_email.clone() });
            authors.len() as u32 - 1
        });
        if i >= start {
            out.push(node(n, author, &row_of));
        }
    }
    FfiGraphPage {
        rev,
        start: start.min(nodes.len()) as u32,
        nodes: out,
        authors,
        lane_count: g.lane_count as u32,
        has_more: g.has_more,
    }
}

fn node(n: &GraphNode, author: u32, row_of: &std::collections::HashMap<&str, u32>) -> FfiGraphNode {
    FfiGraphNode {
        oid: n.oid.clone(),
        summary: n.summary.clone(),
        author,
        time: n.time,
        column: n.column as u32,
        row: n.row as u32,
        parents: n
            .parents
            .iter()
            .map(|p| FfiParentLink {
                row: row_of.get(p.oid.as_str()).copied(),
                from_col: p.from_col as u32,
                to_col: p.to_col as u32,
                color: p.color as u32,
            })
            .collect(),
        refs: n
            .refs
            .iter()
            .map(|r| FfiRefLabel { name: r.name.clone(), kind: r.kind.into(), synced: r.synced })
            .collect(),
        is_merge: n.is_merge,
        is_wip: n.is_wip,
    }
}

// --- snapshot ---------------------------------------------------------------

#[derive(Debug, Clone)]

pub struct FfiRepoInfo {
    pub name: String,
    pub path: String,
    /// Checked-out branch, `None` when HEAD is detached.
    pub head_branch: Option<String>,
    pub detached: bool,
    /// The commit HEAD points at (`None` on an unborn branch).
    pub head_oid: Option<String>,
}

#[derive(Debug, Clone)]

pub struct FfiWorkspace {
    pub name: String,
    pub repos: Vec<String>,
    /// Commit identity override for the workspace's repos.
    pub identity: Option<FfiIdentity>,
    /// Its rail tile's icon (`None`: its first letter).
    pub icon: Option<FfiWorkspaceIcon>,
    /// Its rail tile's background (`0xRRGGBB`; `None`: a color picked from its name).
    pub color: Option<u32>,
}

/// A workspace's icon: a symbol the front end draws, or a stored image (`id`, read from `path`).
#[derive(Debug, Clone, PartialEq, Eq)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiWorkspaceIcon {
    Symbol { name: String },
    Image { id: String, path: String },
}

impl From<&WorkspaceIcon> for FfiWorkspaceIcon {
    fn from(icon: &WorkspaceIcon) -> Self {
        match icon {
            WorkspaceIcon::Symbol(name) => FfiWorkspaceIcon::Symbol { name: name.clone() },
            WorkspaceIcon::Image(id) => FfiWorkspaceIcon::Image {
                id: id.clone(),
                path: Settings::icon_path(id).map(|p| path_str(&p)).unwrap_or_default(),
            },
        }
    }
}

#[derive(Debug, Clone)]

pub struct FfiBranch {
    pub name: String,
    pub kind: FfiBranchKind,
    pub is_head: bool,
    pub ahead: u32,
    pub behind: u32,
    /// Hex oid the branch points at.
    pub target: Option<String>,
    /// Full ref name (`refs/heads/…` / `refs/remotes/…`), as the graph filter uses.
    pub full_ref: String,
}

#[derive(Debug, Clone)]

pub struct FfiTag {
    pub name: String,
    pub oid: String,
}

#[derive(Debug, Clone)]

pub struct FfiStash {
    pub index: u32,
    pub oid: String,
    pub message: String,
    pub branch: Option<String>,
    pub time: i64,
}

#[derive(Debug, Clone)]

pub struct FfiWorktree {
    /// `None` for the main worktree.
    pub name: Option<String>,
    pub path: String,
    pub branch: Option<String>,
    pub head: Option<String>,
    pub prunable: bool,
    pub current: bool,
}

#[derive(Debug, Clone)]

pub struct FfiStatusEntry {
    pub path: String,
    pub change: FfiChangeKind,
}

#[derive(Debug, Clone)]

pub struct FfiStatus {
    pub staged: Vec<FfiStatusEntry>,
    pub unstaged: Vec<FfiStatusEntry>,
}

#[derive(Debug, Clone)]

pub struct FfiOngoing {
    pub op: FfiOperation,
    /// The prepared commit message.
    pub message: String,
    pub conflicts: Vec<String>,
}

/// What left conflicts or a commit to conclude (`git::merge::Operation`).
#[derive(Debug, Clone, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiOperation {
    Merge,
    CherryPick,
    Revert,
    /// `ours`: started in Squirken, so the composer can go on with it; `picks`: commits cherry-picked together.
    Rebase { branch: String, step: u32, total: u32, ours: bool, picks: bool },
    /// Conflicted files with no operation to conclude (a stash applied with conflicts).
    Conflicts,
}

impl From<&Operation> for FfiOperation {
    fn from(op: &Operation) -> Self {
        match op {
            Operation::Merge => FfiOperation::Merge,
            Operation::CherryPick => FfiOperation::CherryPick,
            Operation::Revert => FfiOperation::Revert,
            Operation::Rebase { branch, step, total, ours, picks } => FfiOperation::Rebase {
                branch: branch.clone(),
                step: *step as u32,
                total: *total as u32,
                ours: *ours,
                picks: *picks,
            },
            Operation::Conflicts => FfiOperation::Conflicts,
        }
    }
}

#[derive(Debug, Clone)]

pub struct FfiFileChange {
    pub path: String,
    pub change: FfiChangeKind,
    pub additions: u32,
    pub deletions: u32,
}

#[derive(Debug, Clone)]

pub struct FfiCommitDetails {
    pub oid: String,
    pub short_oid: String,
    pub summary: String,
    pub body: String,
    pub author_name: String,
    pub author_email: String,
    pub author_time: i64,
    pub committer_name: String,
    pub committer_time: i64,
    pub parents: Vec<String>,
    pub files: Vec<FfiFileChange>,
}

#[derive(Debug, Clone)]

pub struct FfiAmendBase {
    pub message: String,
    /// HEAD is already on its upstream: amending rewrites published history.
    pub pushed: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiRebaseAction {
    Pick,
    /// Replace the subject line.
    Reword { subject: String },
    Squash,
    Fixup,
    Drop,
}

impl From<&RebaseAction> for FfiRebaseAction {
    fn from(a: &RebaseAction) -> Self {
        match a {
            RebaseAction::Pick => FfiRebaseAction::Pick,
            RebaseAction::Reword(subject) => FfiRebaseAction::Reword { subject: subject.clone() },
            RebaseAction::Squash => FfiRebaseAction::Squash,
            RebaseAction::Fixup => FfiRebaseAction::Fixup,
            RebaseAction::Drop => FfiRebaseAction::Drop,
        }
    }
}

impl From<FfiRebaseAction> for RebaseAction {
    fn from(a: FfiRebaseAction) -> Self {
        match a {
            FfiRebaseAction::Pick => RebaseAction::Pick,
            FfiRebaseAction::Reword { subject } => RebaseAction::Reword(subject),
            FfiRebaseAction::Squash => RebaseAction::Squash,
            FfiRebaseAction::Fixup => RebaseAction::Fixup,
            FfiRebaseAction::Drop => RebaseAction::Drop,
        }
    }
}

#[derive(Debug, Clone)]

pub struct FfiRebaseStep {
    pub oid: String,
    pub short_oid: String,
    pub summary: String,
    pub author: String,
    pub action: FfiRebaseAction,
}

#[derive(Debug, Clone)]

pub struct FfiRebasePlan {
    pub branch: String,
    pub base_short: String,
    /// Oldest first, like `git rebase -i`.
    pub steps: Vec<FfiRebaseStep>,
    pub flattened_merges: u32,
    /// Commits left out because the base already has the same change.
    pub already_upstream: u32,
    /// Why the plan can't run as is, if it can't.
    pub problem: Option<String>,
    pub resulting_commits: u32,
}

fn rebase_plan(p: &RebasePlan) -> FfiRebasePlan {
    FfiRebasePlan {
        branch: p.branch.clone(),
        base_short: p.base_short.clone(),
        steps: p
            .steps
            .iter()
            .map(|s| FfiRebaseStep {
                oid: s.oid.clone(),
                short_oid: s.short_oid.clone(),
                summary: s.summary.clone(),
                author: s.author.clone(),
                action: (&s.action).into(),
            })
            .collect(),
        flattened_merges: p.flattened_merges as u32,
        already_upstream: p.already_upstream as u32,
        problem: p.problem(),
        resulting_commits: p.resulting_commits() as u32,
    }
}

#[derive(Debug, Clone)]

pub struct FfiEditSession {
    /// The file's text is `SquirkenCore::edit_text()`, read once per session.
    pub path: String,
    pub dirty: bool,
    pub saving: bool,
}

/// Which version of the files the file browser shows.
#[derive(Debug, Clone, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiTreeSource {
    WorkingTree,
    Commit { oid: String },
}

impl From<&TreeSource> for FfiTreeSource {
    fn from(s: &TreeSource) -> Self {
        match s {
            TreeSource::WorkingTree => FfiTreeSource::WorkingTree,
            TreeSource::Commit(oid) => FfiTreeSource::Commit { oid: oid.clone() },
        }
    }
}

impl From<FfiTreeSource> for TreeSource {
    fn from(s: FfiTreeSource) -> Self {
        match s {
            FfiTreeSource::WorkingTree => TreeSource::WorkingTree,
            FfiTreeSource::Commit { oid } => TreeSource::Commit(oid),
        }
    }
}

/// The file browser, while shown: its file list is `files_list()`, its open file `open_file()`.
#[derive(Debug, Clone)]

pub struct FfiFileBrowser {
    pub source: FfiTreeSource,
    pub open_path: Option<String>,
}

/// One line of the file open in the file browser.
#[derive(Debug, Clone)]

pub struct FfiFileLine {
    pub text: String,
    pub spans: Vec<FfiSpan>,
}

/// What the file open in the file browser holds.
#[derive(Debug, Clone)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiFileContent {
    /// Its lines come by pages: `file_lines()`.
    Text { line_count: u32 },
    Binary,
    /// Its size in bytes.
    TooLarge { size: u64 },
}

/// The file open in the file browser.
#[derive(Debug, Clone)]

pub struct FfiFileView {
    pub path: String,
    pub content: FfiFileContent,
}

pub(crate) fn file_view(f: &OpenFile) -> FfiFileView {
    let content = match &f.content {
        FileContent::Text(text) => FfiFileContent::Text { line_count: text.lines().count() as u32 },
        FileContent::Binary => FfiFileContent::Binary,
        FileContent::TooLarge(size) => FfiFileContent::TooLarge { size: *size },
    };
    FfiFileView { path: f.path.clone(), content }
}

/// Up to `count` lines of `f` from line `start` (0-based), highlighted.
pub(crate) fn file_lines(f: &OpenFile, start: usize, count: usize) -> Vec<FfiFileLine> {
    let FileContent::Text(text) = &f.content else { return Vec::new() };
    text.lines()
        .enumerate()
        .skip(start)
        .take(count)
        .map(|(i, line)| FfiFileLine {
            text: line.to_string(),
            spans: f.spans.as_ref().and_then(|s| s.get(i)).map(|l| ffi_spans(l)).unwrap_or_default(),
        })
        .collect()
}

#[derive(Debug, Clone)]

pub struct FfiTransfer {
    pub label: String,
    pub detail: String,
    pub fraction: f32,
    pub indeterminate: bool,
}

impl From<&Transfer> for FfiTransfer {
    fn from(t: &Transfer) -> Self {
        FfiTransfer {
            label: t.label.clone(),
            detail: t.detail.clone(),
            fraction: t.fraction,
            indeterminate: t.indeterminate,
        }
    }
}

#[derive(Debug, Clone)]

pub struct FfiBulk {
    /// "Fetching" or "Pulling".
    pub verb: String,
    pub done: u32,
    pub total: u32,
}

#[derive(Debug, Clone)]

pub struct FfiRepoSummary {
    pub name: String,
    pub head_branch: Option<String>,
    pub detached: bool,
    pub has_upstream: bool,
    pub ahead: u32,
    pub behind: u32,
    pub changes: u32,
    pub conflicts: u32,
    /// An interrupted operation (merge, rebase…), if any.
    pub operation: Option<String>,
    pub last_summary: Option<String>,
    pub last_time: Option<i64>,
    pub blocked: bool,
}

/// One row of the workspace overview: `summary` while known, `error` if it
/// couldn't be read, neither while it loads.
#[derive(Debug, Clone)]
pub struct FfiOverviewRow {
    pub path: String,
    pub name: String,
    pub summary: Option<FfiRepoSummary>,
    pub error: Option<String>,
    /// Included by "Pull all".
    pub pullable: bool,
}

/// One changed path on one side, with its patch (no syntax spans), for the
/// workspace's side-by-side changes.
#[derive(Debug, Clone)]
pub struct FfiChangedFile {
    pub path: String,
    pub change: FfiChangeKind,
    pub staged: bool,
    pub additions: u32,
    pub deletions: u32,
    pub binary: bool,
    /// Empty when binary or `too_large`.
    pub hunks: Vec<FfiHunk>,
    /// The patch was too long to preview: only the counts are known.
    pub too_large: bool,
}

/// One repository's column of the workspace's side-by-side changes: `files`
/// once read (empty: clean), `error` if they couldn't be, `loading` until then.
#[derive(Debug, Clone)]
pub struct FfiRepoChanges {
    pub path: String,
    pub name: String,
    pub head_branch: Option<String>,
    pub files: Vec<FfiChangedFile>,
    pub additions: u32,
    pub deletions: u32,
    pub error: Option<String>,
    pub loading: bool,
}

/// The workspace's changes for a front end holding an older `changes_rev`: every repository (`full`) or those that moved.
#[derive(Debug, Clone)]
pub struct FfiChangesUpdate {
    /// The `changes_rev` it brings the front end to.
    pub rev: u64,
    /// `repos` (in workspace order) replaces the whole table, else each replaces its own entry by path (or is new).
    pub full: bool,
    pub repos: Vec<FfiRepoChanges>,
}

/// A repository's row of `workspace_changes_since` taken under the lock: path, HEAD branch, shared changes.
pub(crate) type ChangesRow =
    (std::path::PathBuf, Option<String>, Option<Arc<Result<git::changes::RepoChanges, String>>>);

/// What `workspace_changes_since` needs, cheap to take under the core lock.
pub(crate) fn workspace_changes_rows(s: &State, known_rev: u64) -> (u64, bool, Vec<ChangesRow>) {
    if !s.changes_shown {
        return (s.changes_rev, true, Vec::new());
    }
    let changed = s.changes_since(known_rev);
    let repos = s.workspace().map(|ws| ws.repos.as_slice()).unwrap_or_default();
    let rows = repos
        .iter()
        .filter(|p| changed.as_ref().is_none_or(|c| c.contains(&p.as_path())) || !s.changes.contains_key(*p))
        .map(|p| {
            let head_branch = match s.summaries.get(p) {
                Some(Ok(sum)) => sum.head_branch.clone(),
                _ => None,
            };
            (p.clone(), head_branch, s.changes.get(p).cloned())
        })
        .collect();
    (s.changes_rev, changed.is_none(), rows)
}

/// The records of `workspace_changes_rows` (outside the core lock).
pub(crate) fn workspace_changes(rows: Vec<ChangesRow>) -> Vec<FfiRepoChanges> {
    rows.into_iter()
        .map(|(p, head_branch, changes)| {
            let mut row = FfiRepoChanges {
                path: path_str(&p),
                name: squirken_core::controller::repo_display_name(&p),
                head_branch,
                files: Vec::new(),
                additions: 0,
                deletions: 0,
                error: None,
                loading: false,
            };
            match changes.as_deref() {
                Some(Ok(c)) => {
                    row.additions = c.additions() as u32;
                    row.deletions = c.deletions() as u32;
                    row.files = c.files.iter().map(changed_file).collect();
                }
                Some(Err(e)) => row.error = Some(e.clone()),
                None => row.loading = true,
            }
            row
        })
        .collect()
}

fn changed_file(f: &git::changes::ChangedFile) -> FfiChangedFile {
    FfiChangedFile {
        path: f.path.clone(),
        change: f.change.into(),
        staged: f.staged,
        additions: f.additions as u32,
        deletions: f.deletions as u32,
        binary: f.binary,
        hunks: f.hunks.iter().map(plain_hunk).collect(),
        too_large: f.too_large,
    }
}

/// A hunk without syntax spans (previews: workspace changes, pull request files).
fn plain_hunk(h: &DiffHunk) -> FfiHunk {
    FfiHunk {
        header: h.header.clone(),
        lines: h
            .lines
            .iter()
            .map(|l| FfiLine {
                kind: l.kind.into(),
                old_lineno: l.old_lineno,
                new_lineno: l.new_lineno,
                content: l.content.clone(),
                spans: Vec::new(),
            })
            .collect(),
    }
}

fn summary(s: &RepoSummary) -> FfiRepoSummary {
    FfiRepoSummary {
        name: s.name.clone(),
        head_branch: s.head_branch.clone(),
        detached: s.detached,
        has_upstream: s.has_upstream,
        ahead: s.ahead as u32,
        behind: s.behind as u32,
        changes: s.changes as u32,
        conflicts: s.conflicts as u32,
        operation: s.operation.map(str::to_string),
        last_summary: s.last_summary.clone(),
        last_time: s.last_time,
        blocked: s.is_blocked(),
    }
}

#[derive(Debug, Clone)]

pub struct FfiForgeRepo {
    pub full_name: String,
    pub description: Option<String>,
    pub private: bool,
    pub default_branch: String,
    pub stars: u32,
    /// SSH if available, else HTTPS.
    pub clone_url: Option<String>,
    pub ssh_url: Option<String>,
}

fn forge_repo(r: &RepoEntry) -> FfiForgeRepo {
    FfiForgeRepo {
        full_name: r.full_name.clone(),
        description: r.description.clone(),
        private: r.private,
        default_branch: r.default_branch.clone(),
        stars: r.stars,
        clone_url: r.preferred_clone_url(),
        ssh_url: r.ssh_url.clone(),
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiForgeKind {
    Github,
    Gitea,
    AzureDevOps,
}

impl From<FfiForgeKind> for ForgeKind {
    fn from(k: FfiForgeKind) -> Self {
        match k {
            FfiForgeKind::Github => ForgeKind::GitHub,
            FfiForgeKind::Gitea => ForgeKind::Gitea,
            FfiForgeKind::AzureDevOps => ForgeKind::AzureDevOps,
        }
    }
}

impl From<ForgeKind> for FfiForgeKind {
    fn from(k: ForgeKind) -> Self {
        match k {
            ForgeKind::GitHub => FfiForgeKind::Github,
            ForgeKind::Gitea => FfiForgeKind::Gitea,
            ForgeKind::AzureDevOps => FfiForgeKind::AzureDevOps,
        }
    }
}

/// A connected hosting account.
#[derive(Debug, Clone)]
pub struct FfiForge {
    /// Stable id, the argument of `ForgeSearch` / `DisconnectForge`.
    pub id: String,
    pub kind: FfiForgeKind,
    /// `GitHub · login` / `host · login`.
    pub label: String,
    pub login: String,
    /// Gitea: the server; Azure DevOps: the organization.
    pub url: Option<String>,
    pub busy: bool,
    pub repos: Vec<FfiForgeRepo>,
}

fn forge(f: &ForgeConn) -> FfiForge {
    FfiForge {
        id: f.account.id(),
        kind: f.account.kind.into(),
        label: f.account.label(),
        login: f.account.login.clone(),
        url: f.account.url.clone(),
        busy: f.busy,
        repos: f.repos.iter().map(forge_repo).collect(),
    }
}

#[derive(Debug, Clone)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiRegion {
    Common { text: String },
    Conflict { ours_label: String, theirs_label: String, ours: String, base: Option<String>, theirs: String },
}

#[derive(Debug, Clone)]

pub struct FfiConflictFile {
    pub path: String,
    pub regions: Vec<FfiRegion>,
    /// Binary or delete/modify: only a whole side can be taken.
    pub whole_file_only: bool,
    pub has_ours: bool,
    pub has_theirs: bool,
    pub conflict_count: u32,
}

pub(crate) fn conflict(c: &ConflictFile) -> FfiConflictFile {
    FfiConflictFile {
        path: c.path.clone(),
        regions: c
            .regions
            .iter()
            .map(|r| match r {
                Region::Common(text) => FfiRegion::Common { text: text.clone() },
                Region::Conflict(c) => FfiRegion::Conflict {
                    ours_label: c.ours_label.clone(),
                    theirs_label: c.theirs_label.clone(),
                    ours: c.ours.clone(),
                    base: c.base.clone(),
                    theirs: c.theirs.clone(),
                },
            })
            .collect(),
        whole_file_only: c.whole_file_only,
        has_ours: c.has_ours,
        has_theirs: c.has_theirs,
        conflict_count: c.conflict_count() as u32,
    }
}

#[derive(Debug, Clone)]

pub struct FfiRefFilter {
    pub hidden: Vec<String>,
    pub solo: Vec<String>,
}

/// Everything cheap, pulled on every change; the long lists have their own getters, pulled when their revision moves.
#[derive(Debug, Clone)]
pub struct FfiSnapshot {
    pub revision: u64,
    pub graph_rev: u64,
    pub diff_rev: u64,
    /// Moves when `refs()` (branches, tags, stashes) changes.
    pub refs_rev: u64,
    /// Moves when `status()` changes.
    pub status_rev: u64,
    /// Moves when `commit_details()` changes.
    pub details_rev: u64,
    /// Moves when the workspace's changes in progress (`workspace_changes_since()`) change.
    pub changes_rev: u64,
    /// Moves when the file browser's source or file list (`files_list()`) changes.
    pub files_rev: u64,
    /// Moves when the file browser's open file (`open_file()`) changes.
    pub file_rev: u64,
    /// Moves when `pulls` or the pull request lists (`pull_requests()`) change.
    pub pulls_rev: u64,
    /// Moves when the pull request shown in detail (`pull_detail()`) changes.
    pub pull_rev: u64,
    /// Moves when `actions` or the workflow and run lists (`workflows()`, `workflow_runs()`) change.
    pub actions_rev: u64,
    /// Moves when the run shown in detail (`run_detail()`) changes.
    pub run_rev: u64,

    pub workspaces: Vec<FfiWorkspace>,
    pub active_workspace: u32,
    pub overview: Vec<FfiOverviewRow>,
    pub bulk: Option<FfiBulk>,

    pub repo: Option<FfiRepoInfo>,
    /// The identity commits are made with (workspace override > git config > saved default).
    pub identity: FfiIdentity,
    /// The saved default identity (Settings › Identity).
    pub default_identity: FfiIdentity,
    /// Fetch / pull drop remote-tracking branches deleted on the remote (Settings › General).
    pub fetch_prune: bool,
    pub ongoing: Option<FfiOngoing>,
    pub ref_filter: FfiRefFilter,

    pub selection: FfiSelection,
    pub diff_request: Option<FfiDiffRequest>,
    pub edit: Option<FfiEditSession>,
    pub files: Option<FfiFileBrowser>,
    /// The open repository's pull requests (`None`: its remote is on no connected account).
    pub pulls: Option<FfiPulls>,
    /// The open repository's CI workflows and runs (`None` with `pulls`).
    pub actions: Option<FfiActions>,

    pub amend: bool,
    pub amend_base: Option<FfiAmendBase>,
    pub rebase: Option<FfiRebasePlan>,
    pub rebase_running: bool,

    pub transfer: Option<FfiTransfer>,
    pub busy: Option<String>,
    /// Connected hosting accounts, in the order they were added.
    pub forges: Vec<FfiForge>,
    /// A token is being verified (the "add an account" form).
    pub forge_connecting: bool,
    pub window_focused: bool,
    pub watcher_ok: bool,
    pub update: FfiUpdate,
}

pub(crate) fn snapshot(s: &State) -> FfiSnapshot {
    let workspace_repos = s.workspace().map(|ws| ws.repos.clone()).unwrap_or_default();
    let filter = s.ref_filter();
    FfiSnapshot {
        revision: s.revision,
        refs_rev: s.refs_rev,
        status_rev: s.status_rev,
        details_rev: s.details_rev,
        changes_rev: s.changes_rev,
        files_rev: s.files_rev,
        file_rev: s.file_rev,
        pulls_rev: s.pulls_rev,
        pull_rev: s.pull_rev,
        actions_rev: s.actions_rev,
        run_rev: s.run_rev,
        graph_rev: s.graph_rev,
        diff_rev: s.diff_rev,
        workspaces: s
            .settings
            .workspaces
            .iter()
            .map(|ws| FfiWorkspace {
                name: ws.name.clone(),
                repos: ws.repos.iter().map(|p| path_str(p)).collect(),
                identity: ws.identity.as_ref().map(Into::into),
                icon: ws.icon.as_ref().map(Into::into),
                color: ws.color,
            })
            .collect(),
        active_workspace: s.settings.active_workspace as u32,
        overview: workspace_repos
            .iter()
            .map(|p| {
                let (summary, error) = match s.summaries.get(p) {
                    Some(Ok(sum)) => (Some(summary(sum)), None),
                    Some(Err(e)) => (None, Some(e.clone())),
                    None => (None, None),
                };
                FfiOverviewRow {
                    path: path_str(p),
                    name: squirken_core::controller::repo_display_name(p),
                    summary,
                    error,
                    pullable: s.pullable(p),
                }
            })
            .collect(),
        bulk: s.bulk.as_ref().map(|b| FfiBulk {
            verb: match b.kind {
                BulkKind::Fetch => "Fetching",
                BulkKind::Pull => "Pulling",
            }
            .into(),
            done: b.done as u32,
            total: (b.done + b.pending) as u32,
        }),
        repo: s.repo_info.as_ref().map(|i| FfiRepoInfo {
            name: i.name.clone(),
            path: path_str(&i.path),
            head_branch: i.head_branch.clone(),
            detached: i.detached,
            head_oid: i.head_oid.clone(),
        }),
        identity: (&s.identity).into(),
        default_identity: FfiIdentity {
            name: s.settings.author_name.clone(),
            email: s.settings.author_email.clone(),
        },
        fetch_prune: s.settings.fetch.prune,
        ongoing: s.ongoing.as_ref().map(|o| FfiOngoing {
            op: (&o.op).into(),
            message: o.message.clone(),
            conflicts: o.conflicts.clone(),
        }),
        ref_filter: FfiRefFilter {
            hidden: filter.hidden.iter().cloned().collect(),
            solo: filter.solo.iter().cloned().collect(),
        },
        selection: match &s.selection {
            Selection::None => FfiSelection::None,
            Selection::WorkingTree => FfiSelection::WorkingTree,
            Selection::Commit(oid) => FfiSelection::Commit { oid: oid.clone() },
        },
        diff_request: s.diff_request.as_ref().map(Into::into),
        edit: s.edit.as_ref().map(|e| FfiEditSession {
            path: e.file.path.clone(),
            dirty: e.dirty,
            saving: e.saving,
        }),
        files: s.files.as_ref().map(|f| FfiFileBrowser {
            source: (&f.source).into(),
            open_path: f.open.as_ref().map(|o| o.path.clone()),
        }),
        pulls: s.pulls.as_ref().map(pulls),
        actions: s.actions.as_ref().map(actions),
        amend: s.amend,
        amend_base: s.amend_base.as_ref().map(|b| FfiAmendBase { message: b.message.clone(), pushed: b.pushed }),
        rebase: s.rebase.as_ref().map(rebase_plan),
        rebase_running: s.rebase_running,
        transfer: s.transfer.as_ref().map(Into::into),
        busy: s.busy.clone(),
        forges: s.forges.iter().map(forge).collect(),
        forge_connecting: s.forge_connecting,
        window_focused: s.window_focused,
        watcher_ok: s.watcher_ok,
        update: update(s),
    }
}

/// The branches, tags, stashes and worktrees — pulled when `refs_rev` moves.
#[derive(Debug, Clone)]
pub struct FfiRefs {
    pub branches: Vec<FfiBranch>,
    pub tags: Vec<FfiTag>,
    pub stashes: Vec<FfiStash>,
    pub worktrees: Vec<FfiWorktree>,
}

pub(crate) fn refs(s: &State) -> FfiRefs {
    FfiRefs {
        branches: s
            .branches
            .iter()
            .map(|b| {
                let (kind, full_ref) = match b.kind {
                    git::branch::BranchKind::Local => (FfiBranchKind::Local, format!("refs/heads/{}", b.name)),
                    git::branch::BranchKind::Remote => (FfiBranchKind::Remote, format!("refs/remotes/{}", b.name)),
                };
                FfiBranch {
                    name: b.name.clone(),
                    kind,
                    is_head: b.is_head,
                    ahead: b.ahead as u32,
                    behind: b.behind as u32,
                    target: b.target.clone(),
                    full_ref,
                }
            })
            .collect(),
        tags: s.tags.iter().map(|(name, oid)| FfiTag { name: name.clone(), oid: oid.clone() }).collect(),
        stashes: s
            .stashes
            .iter()
            .map(|st| FfiStash {
                index: st.index as u32,
                oid: st.oid.clone(),
                message: st.message.clone(),
                branch: st.branch.clone(),
                time: st.time,
            })
            .collect(),
        worktrees: s
            .worktrees
            .iter()
            .map(|w| FfiWorktree {
                name: w.name.clone(),
                path: path_str(&w.path),
                branch: w.branch.clone(),
                head: w.head.clone(),
                prunable: w.prunable,
                current: w.current,
            })
            .collect(),
    }
}

pub(crate) fn status(s: &State) -> FfiStatus {
    let entries = |list: &[git::status::StatusEntry]| {
        list.iter().map(|e| FfiStatusEntry { path: e.path.clone(), change: e.change.into() }).collect()
    };
    FfiStatus { staged: entries(&s.status.staged), unstaged: entries(&s.status.unstaged) }
}

pub(crate) fn commit_details(s: &State) -> Option<FfiCommitDetails> {
    s.commit_details.as_ref().map(|d| FfiCommitDetails {
        oid: d.oid.clone(),
        short_oid: d.short_oid.clone(),
        summary: d.summary.clone(),
        body: d.body.clone(),
        author_name: d.author_name.clone(),
        author_email: d.author_email.clone(),
        author_time: d.author_time,
        committer_name: d.committer_name.clone(),
        committer_time: d.committer_time,
        parents: d.parents.clone(),
        files: d
            .files
            .iter()
            .map(|f| FfiFileChange {
                path: f.path.clone(),
                change: f.change.into(),
                additions: f.additions as u32,
                deletions: f.deletions as u32,
            })
            .collect(),
    })
}

// --- pull requests ----------------------------------------------------------

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiPullState {
    Open,
    Draft,
    Merged,
    Closed,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiCheckState {
    Pending,
    Success,
    Failure,
    Skipped,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiReviewVerdict {
    Approve,
    RequestChanges,
    Comment,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiMergeMethod {
    Merge,
    Squash,
    Rebase,
}

impl From<PullState> for FfiPullState {
    fn from(s: PullState) -> Self {
        match s {
            PullState::Open => FfiPullState::Open,
            PullState::Draft => FfiPullState::Draft,
            PullState::Merged => FfiPullState::Merged,
            PullState::Closed => FfiPullState::Closed,
        }
    }
}

impl From<CheckState> for FfiCheckState {
    fn from(c: CheckState) -> Self {
        match c {
            CheckState::Pending => FfiCheckState::Pending,
            CheckState::Success => FfiCheckState::Success,
            CheckState::Failure => FfiCheckState::Failure,
            CheckState::Skipped => FfiCheckState::Skipped,
        }
    }
}

impl From<FfiReviewVerdict> for ReviewVerdict {
    fn from(v: FfiReviewVerdict) -> Self {
        match v {
            FfiReviewVerdict::Approve => ReviewVerdict::Approve,
            FfiReviewVerdict::RequestChanges => ReviewVerdict::RequestChanges,
            FfiReviewVerdict::Comment => ReviewVerdict::Comment,
        }
    }
}

impl From<ReviewVerdict> for FfiReviewVerdict {
    fn from(v: ReviewVerdict) -> Self {
        match v {
            ReviewVerdict::Approve => FfiReviewVerdict::Approve,
            ReviewVerdict::RequestChanges => FfiReviewVerdict::RequestChanges,
            ReviewVerdict::Comment => FfiReviewVerdict::Comment,
        }
    }
}

impl From<FfiMergeMethod> for MergeMethod {
    fn from(m: FfiMergeMethod) -> Self {
        match m {
            FfiMergeMethod::Merge => MergeMethod::Merge,
            FfiMergeMethod::Squash => MergeMethod::Squash,
            FfiMergeMethod::Rebase => MergeMethod::Rebase,
        }
    }
}

/// Where the open repository's pull requests are read from, and what is running.
#[derive(Debug, Clone)]
pub struct FfiPulls {
    /// `owner/name` (Azure DevOps: `project/name`).
    pub repo: String,
    pub remote: String,
    /// The merged and closed ones were listed (`RefreshPulls { closed: true }`).
    pub closed_loaded: bool,
    pub loading: bool,
    pub acting: bool,
    pub selected: Option<u32>,
}

fn pulls(p: &Pulls) -> FfiPulls {
    FfiPulls {
        repo: format!("{}/{}", p.slug.owner, p.slug.name),
        remote: p.remote.clone(),
        closed_loaded: p.closed.is_some(),
        loading: p.is_loading(),
        acting: p.acting,
        selected: p.selected.map(|n| n as u32),
    }
}

#[derive(Debug, Clone)]
pub struct FfiPullRequest {
    pub number: u32,
    pub title: String,
    pub author: String,
    pub state: FfiPullState,
    pub source: String,
    pub target: String,
    /// Unix seconds.
    pub updated: i64,
}

pub(crate) fn pull_request(p: &PullRequest) -> FfiPullRequest {
    FfiPullRequest {
        number: p.number as u32,
        title: p.title.clone(),
        author: p.author.clone(),
        state: p.state.into(),
        source: p.source.clone(),
        target: p.target.clone(),
        updated: p.updated,
    }
}

#[derive(Debug, Clone)]
pub struct FfiPullCommit {
    pub oid: String,
    pub summary: String,
    pub author: String,
    pub time: i64,
}

#[derive(Debug, Clone)]
pub struct FfiPullFile {
    pub path: String,
    pub additions: u32,
    pub deletions: u32,
    /// Empty when the forge gives no patch (Azure DevOps) or it is too long.
    pub hunks: Vec<FfiHunk>,
}

#[derive(Debug, Clone)]
pub struct FfiPullReview {
    pub author: String,
    pub verdict: FfiReviewVerdict,
    pub body: String,
    /// Unix seconds; 0 when the forge doesn't say (Azure DevOps votes).
    pub time: i64,
}

#[derive(Debug, Clone)]
pub struct FfiPullComment {
    pub author: String,
    pub body: String,
    pub time: i64,
    /// The file and line it is on, for a review comment.
    pub path: Option<String>,
    pub line: Option<u32>,
}

#[derive(Debug, Clone)]
pub struct FfiPullCheck {
    pub name: String,
    pub state: FfiCheckState,
    pub description: String,
    pub url: Option<String>,
}

#[derive(Debug, Clone)]
pub struct FfiPullDetail {
    pub pull: FfiPullRequest,
    pub body: String,
    /// Whether it merges cleanly (`None`: not computed yet).
    pub mergeable: Option<bool>,
    /// The CI checks' combined state (`None`: none that count).
    pub check_state: Option<FfiCheckState>,
    pub checks: Vec<FfiPullCheck>,
    pub commits: Vec<FfiPullCommit>,
    pub files: Vec<FfiPullFile>,
    pub reviews: Vec<FfiPullReview>,
    pub comments: Vec<FfiPullComment>,
}

pub(crate) fn pull_detail(d: &PullDetail) -> FfiPullDetail {
    let commit = |c: &PullCommit| FfiPullCommit {
        oid: c.oid.clone(),
        summary: c.summary.clone(),
        author: c.author.clone(),
        time: c.time,
    };
    let check = |c: &PullCheck| FfiPullCheck {
        name: c.name.clone(),
        state: c.state.into(),
        description: c.description.clone(),
        url: c.url.clone(),
    };
    let file = |f: &PullFile| FfiPullFile {
        path: f.path.clone(),
        additions: f.additions,
        deletions: f.deletions,
        hunks: f.hunks.iter().map(plain_hunk).collect(),
    };
    let review = |r: &PullReview| FfiPullReview {
        author: r.author.clone(),
        verdict: r.verdict.into(),
        body: r.body.clone(),
        time: r.time,
    };
    let comment = |c: &PullComment| FfiPullComment {
        author: c.author.clone(),
        body: c.body.clone(),
        time: c.time,
        path: c.path.clone(),
        line: c.line,
    };
    FfiPullDetail {
        pull: pull_request(&d.pull),
        body: d.body.clone(),
        mergeable: d.mergeable,
        check_state: d.check_state().map(Into::into),
        checks: d.checks.iter().map(check).collect(),
        commits: d.commits.iter().map(commit).collect(),
        files: d.files.iter().map(file).collect(),
        reviews: d.reviews.iter().map(review).collect(),
        comments: d.comments.iter().map(comment).collect(),
    }
}

// --- actions ----------------------------------------------------------------

/// What the open repository's CI can do, and what is running.
#[derive(Debug, Clone)]
pub struct FfiActions {
    pub loading: bool,
    pub acting: bool,
    pub selected: Option<i64>,
    /// The forge can run a run's every job again, its failed ones, or cancel it.
    pub rerun_all: bool,
    pub rerun_failed: bool,
    pub cancel: bool,
}

fn actions(a: &Actions) -> FfiActions {
    FfiActions {
        loading: a.is_loading(),
        acting: a.acting,
        selected: a.selected.map(|id| id as i64),
        rerun_all: a.support.rerun_all,
        rerun_failed: a.support.rerun_failed,
        cancel: a.support.cancel,
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiInputKind {
    Text,
    Boolean,
    Number,
    Choice { options: Vec<String> },
    Environment,
}

#[derive(Debug, Clone)]
pub struct FfiWorkflowInput {
    pub name: String,
    pub description: String,
    pub kind: FfiInputKind,
    /// Its default as text (`true` / `false` for a boolean).
    pub default: String,
    pub required: bool,
}

/// An input's value for `FfiCommand::DispatchWorkflow`.
#[derive(Debug, Clone)]
pub struct FfiInputValue {
    pub name: String,
    pub value: String,
}

#[derive(Debug, Clone)]
pub struct FfiWorkflow {
    pub id: String,
    pub name: String,
    /// What ties its runs to it (`FfiWorkflowRun::key`).
    pub key: String,
    /// It can be run by hand.
    pub dispatchable: bool,
    pub inputs: Vec<FfiWorkflowInput>,
}

pub(crate) fn workflow(w: &Workflow) -> FfiWorkflow {
    let input = |i: &squirken_core::actions::WorkflowInput| FfiWorkflowInput {
        name: i.name.clone(),
        description: i.description.clone(),
        kind: match &i.kind {
            InputKind::Text => FfiInputKind::Text,
            InputKind::Boolean => FfiInputKind::Boolean,
            InputKind::Number => FfiInputKind::Number,
            InputKind::Choice(options) => FfiInputKind::Choice { options: options.clone() },
            InputKind::Environment => FfiInputKind::Environment,
        },
        default: i.default.clone(),
        required: i.required,
    };
    FfiWorkflow {
        id: w.id.clone(),
        name: w.name.clone(),
        key: w.key.clone(),
        dispatchable: w.dispatchable,
        inputs: w.inputs.iter().map(input).collect(),
    }
}

#[derive(Debug, Clone)]
pub struct FfiWorkflowRun {
    pub id: i64,
    pub workflow: String,
    pub key: String,
    pub title: String,
    pub number: String,
    pub branch: String,
    pub event: String,
    pub actor: String,
    pub state: FfiCheckState,
    pub updated: i64,
    pub url: String,
}

pub(crate) fn workflow_run(r: &WorkflowRun) -> FfiWorkflowRun {
    FfiWorkflowRun {
        id: r.id as i64,
        workflow: r.workflow.clone(),
        key: r.key.clone(),
        title: r.title.clone(),
        number: r.number.clone(),
        branch: r.branch.clone(),
        event: r.event.clone(),
        actor: r.actor.clone(),
        state: r.state.into(),
        updated: r.updated,
        url: r.url.clone(),
    }
}

#[derive(Debug, Clone)]
pub struct FfiRunStep {
    pub name: String,
    pub state: FfiCheckState,
}

#[derive(Debug, Clone)]
pub struct FfiRunJob {
    pub name: String,
    pub state: FfiCheckState,
    pub url: Option<String>,
    pub steps: Vec<FfiRunStep>,
}

#[derive(Debug, Clone)]
pub struct FfiRunDetail {
    pub run: FfiWorkflowRun,
    pub jobs: Vec<FfiRunJob>,
}

pub(crate) fn run_detail(d: &RunDetail) -> FfiRunDetail {
    let job = |j: &squirken_core::actions::RunJob| FfiRunJob {
        name: j.name.clone(),
        state: j.state.into(),
        url: j.url.clone(),
        steps: j.steps.iter().map(|s| FfiRunStep { name: s.name.clone(), state: s.state.into() }).collect(),
    };
    FfiRunDetail { run: workflow_run(&d.run), jobs: d.jobs.iter().map(job).collect() }
}

// --- self-update ------------------------------------------------------------

#[derive(Debug, Clone, PartialEq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
/// Where the self-update stands.
pub enum FfiUpdateState {
    Idle,
    Checking,
    UpToDate,
    Available,
    Downloading { fraction: f32 },
    Installing,
    Failed { message: String },
}

/// The newer release found by the last check.
#[derive(Debug, Clone)]
pub struct FfiRelease {
    pub version: String,
    pub notes: String,
}

#[derive(Debug, Clone)]
pub struct FfiUpdate {
    pub state: FfiUpdateState,
    /// This app's version.
    pub current_version: String,
    pub release: Option<FfiRelease>,
    /// The release can be installed in place (else only its page is offered: `OpenReleasePage`).
    pub can_install: bool,
}

fn update(s: &State) -> FfiUpdate {
    FfiUpdate {
        state: match &s.update {
            UpdateState::Idle => FfiUpdateState::Idle,
            UpdateState::Checking => FfiUpdateState::Checking,
            UpdateState::UpToDate => FfiUpdateState::UpToDate,
            UpdateState::Available => FfiUpdateState::Available,
            UpdateState::Downloading(fraction) => FfiUpdateState::Downloading { fraction: *fraction },
            UpdateState::Installing => FfiUpdateState::Installing,
            UpdateState::Failed(message) => FfiUpdateState::Failed { message: message.clone() },
        },
        current_version: squirken_core::update::app_version().to_string(),
        release: s.update_release.as_ref().map(|r| FfiRelease { version: r.version.clone(), notes: r.notes.clone() }),
        can_install: s.update_app.is_some() && s.update_release.as_ref().is_some_and(|r| r.archive.is_some()),
    }
}

// --- diff -------------------------------------------------------------------

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiLineKind {
    Context,
    Added,
    Removed,
}

impl From<DiffLineKind> for FfiLineKind {
    fn from(k: DiffLineKind) -> Self {
        match k {
            DiffLineKind::Context => FfiLineKind::Context,
            DiffLineKind::Added => FfiLineKind::Added,
            DiffLineKind::Removed => FfiLineKind::Removed,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiToken {
    Keyword,
    String,
    Comment,
    Number,
    Function,
    Type,
    Attribute,
}

/// A highlighted run: byte range `start..end` of the line (UTF-16 range of the buffer from `edit_spans`).
#[derive(Debug, Clone)]
pub struct FfiSpan {
    pub start: u32,
    pub end: u32,
    pub token: FfiToken,
}

#[derive(Debug, Clone)]

pub struct FfiLine {
    pub kind: FfiLineKind,
    pub old_lineno: Option<u32>,
    pub new_lineno: Option<u32>,
    pub content: String,
    pub spans: Vec<FfiSpan>,
}

#[derive(Debug, Clone)]

pub struct FfiHunk {
    pub header: String,
    pub lines: Vec<FfiLine>,
}

#[derive(Debug, Clone)]

pub struct FfiCell {
    pub lineno: u32,
    pub text: String,
    pub kind: FfiLineKind,
    pub spans: Vec<FfiSpan>,
}

/// One row of the side-by-side layout: a hunk header (`hunk` = its index), or
/// a pair of cells (either side may be blank).
#[derive(Debug, Clone)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiSideRow {
    Header { hunk: u32, text: String },
    Pair { left: Option<FfiCell>, right: Option<FfiCell> },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]

#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiImageKind {
    Raster,
    Svg,
}

#[derive(Debug, Clone)]

pub struct FfiImageVersion {
    pub data: Vec<u8>,
    pub width: Option<u32>,
    pub height: Option<u32>,
}

#[derive(Debug, Clone)]

pub struct FfiImageDiff {
    pub kind: FfiImageKind,
    pub old: Option<FfiImageVersion>,
    pub new: Option<FfiImageVersion>,
}

/// Which view of a diff `SquirkenCore::diff` builds: only the one on screen
/// crosses the FFI, so a file's text is never copied out twice.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[cfg_attr(frb_expand, flutter_rust_bridge::frb(non_opaque))]
pub enum FfiDiffLayout {
    SideBySide,
    Unified,
}

/// The diff on screen (`State::diff_request` answers which file it is).
#[derive(Debug, Clone)]
pub struct FfiDiff {
    pub path: String,
    pub old_path: Option<String>,
    pub new_path: Option<String>,
    pub binary: bool,
    pub additions: u32,
    pub deletions: u32,
    /// The patch was too long to show: only the counts are known (if even those).
    pub too_large: bool,
    /// Unified layout (empty unless asked for `FfiDiffLayout::Unified`).
    pub hunks: Vec<FfiHunk>,
    /// Side-by-side layout (empty unless asked for `FfiDiffLayout::SideBySide`).
    pub rows: Vec<FfiSideRow>,
    /// No hunks at all, whichever layout was asked for.
    pub empty: bool,
    pub image: Option<FfiImageDiff>,
}

fn spans(side: Option<&FileSpans>, lineno: Option<u32>) -> Vec<FfiSpan> {
    let (Some(side), Some(n)) = (side, lineno) else { return Vec::new() };
    side.get((n as usize).wrapping_sub(1)).map(|line| ffi_spans(line)).unwrap_or_default()
}

pub(crate) fn ffi_spans(line: &[Span]) -> Vec<FfiSpan> {
    line.iter()
        .map(|(start, end, token)| FfiSpan {
            start: *start,
            end: *end,
            token: match token {
                Token::Keyword => FfiToken::Keyword,
                Token::String => FfiToken::String,
                Token::Comment => FfiToken::Comment,
                Token::Number => FfiToken::Number,
                Token::Function => FfiToken::Function,
                Token::Type => FfiToken::Type,
                Token::Attribute => FfiToken::Attribute,
            },
        })
        .collect()
}

/// The diff on screen as taken under the core lock: shared handles on its file, rows, image and highlighting.
pub(crate) type DiffParts =
    (Arc<FileDiff>, Arc<Vec<DiffRow>>, Option<ImageDiff>, Option<Arc<DiffHighlight>>);

/// What `diff` needs, cheap to take under the core lock.
pub(crate) fn diff_parts(s: &State) -> Option<DiffParts> {
    let file = s.diff_file.clone()?;
    Some((file, s.diff_rows.clone(), s.diff_image.clone(), s.diff_highlight.clone()))
}

/// The record of `diff_parts` (outside the core lock).
pub(crate) fn diff((file, rows, image_diff, highlight): DiffParts, layout: FfiDiffLayout) -> FfiDiff {
    let hl = highlight.as_deref();
    let (old_hl, new_hl) = (hl.map(|h| &h.old), hl.map(|h| &h.new));
    let unified = layout == FfiDiffLayout::Unified;
    let hunks = file
        .hunks
        .iter()
        .filter(|_| unified)
        .map(|h| FfiHunk {
            header: h.header.clone(),
            lines: h
                .lines
                .iter()
                .map(|l| {
                    let spans = match l.kind {
                        DiffLineKind::Removed => spans(old_hl, l.old_lineno),
                        _ => spans(new_hl, l.new_lineno),
                    };
                    FfiLine {
                        kind: l.kind.into(),
                        old_lineno: l.old_lineno,
                        new_lineno: l.new_lineno,
                        content: l.content.clone(),
                        spans,
                    }
                })
                .collect(),
        })
        .collect();
    let mut hunk = 0;
    let rows = rows
        .iter()
        .filter(|_| !unified)
        .map(|r| match r {
            DiffRow::Header(text) => {
                hunk += 1;
                FfiSideRow::Header { hunk: hunk - 1, text: text.clone() }
            }
            DiffRow::Pair(pair) => {
                let cell = |c: &Option<git::diff::SideCell>, side| {
                    c.as_ref().map(|c| FfiCell {
                        lineno: c.lineno,
                        text: c.text.clone(),
                        kind: c.kind.into(),
                        spans: spans(side, Some(c.lineno)),
                    })
                };
                FfiSideRow::Pair { left: cell(&pair.left, old_hl), right: cell(&pair.right, new_hl) }
            }
        })
        .collect();
    FfiDiff {
        path: file.display_path().to_string(),
        old_path: file.old_path.clone(),
        new_path: file.new_path.clone(),
        binary: file.binary,
        additions: file.additions as u32,
        deletions: file.deletions as u32,
        too_large: file.too_large,
        hunks,
        rows,
        empty: file.hunks.is_empty(),
        image: image_diff.as_ref().map(image),
    }
}

fn image(i: &ImageDiff) -> FfiImageDiff {
    let version = |v: &ImageVersion| FfiImageVersion {
        data: v.data.to_vec(),
        width: v.dims.map(|d| d.0),
        height: v.dims.map(|d| d.1),
    };
    FfiImageDiff {
        kind: match i.kind {
            ImageKind::Raster => FfiImageKind::Raster,
            ImageKind::Svg => FfiImageKind::Svg,
        },
        old: i.old.as_ref().map(version),
        new: i.new.as_ref().map(version),
    }
}
