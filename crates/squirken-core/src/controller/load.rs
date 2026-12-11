//! Blocking loaders run off the UI thread: a whole repository in one pass, and
//! one file's diff (with image previews and syntax highlighting).

use std::path::Path;

use crate::git::branch::BranchInfo;
use crate::git::diff::{DiffRow, FileDiff};
use crate::git::graph::RefFilter;
use crate::git::RefLabel;
use crate::git::repo::{Identity, RepoInfo};
use crate::git::status::WorkingStatus;
use crate::git::{self, GitError};
use crate::syntax::DiffHighlight;

use super::state::{DiffRequest, GraphBase, ImageDiff, ImageVersion, NewGraph, OpenFile};

/// Bundle of everything loaded for a repository in one blocking pass.
#[derive(Debug, Clone)]
pub struct RepoData {
    pub info: RepoInfo,
    pub identity: Identity,
    pub branches: Vec<BranchInfo>,
    pub status: WorkingStatus,
    pub graph: NewGraph,
    /// Every tag (name → commit oid), from the full decorations — not just the
    /// loaded graph page, so tags on older commits still list in the sidebar.
    pub tags: Vec<(String, String)>,
    pub stashes: Vec<git::stash::StashEntry>,
    pub worktrees: Vec<git::worktrees::WorktreeInfo>,
    pub ongoing: Option<git::merge::Ongoing>,
    /// Ref labels by commit, kept so a "load more" can rebuild the graph
    /// alone (`graph_page`).
    pub decorations: std::sync::Arc<Decorations>,
}

/// The ref labels (branches, tags, HEAD) of each decorated commit.
pub type Decorations = std::collections::HashMap<git2::Oid, Vec<RefLabel>>;

/// Load everything a front end needs for a repository in a single blocking pass, its graph compared with `base`.
pub fn repo_data(path: &Path, limit: usize, filter: &RefFilter, base: &GraphBase) -> Result<RepoData, GitError> {
    let mut repo = git::repo::open(path)?;
    let info = git::repo::info(&repo)?;
    let identity = git::repo::read_identity(&repo)?;
    let branches = git::branch::list(&repo)?;
    let status = git::status::working_status(&repo)?;
    let decorations = git::branch::decorations(&repo)?;
    let graph = git::graph::build(&repo, &decorations, limit, !status.is_clean(), filter)?;

    // All tags, sorted by name, regardless of whether their commit is on the page.
    let mut tag_map: std::collections::BTreeMap<String, String> = std::collections::BTreeMap::new();
    for (oid, labels) in &decorations {
        for l in labels {
            if l.kind == git::RefKind::Tag {
                tag_map.entry(l.name.clone()).or_insert_with(|| oid.to_string());
            }
        }
    }
    let tags = tag_map.into_iter().collect();
    let stashes = git::stash::list(&mut repo)?;
    let worktrees = git::worktrees::list(&repo)?;
    let ongoing = git::merge::ongoing(&repo)?;

    Ok(RepoData {
        info,
        identity,
        branches,
        status,
        graph: NewGraph::compare(graph, base),
        tags,
        stashes,
        worktrees,
        ongoing,
        decorations: std::sync::Arc::new(decorations),
    })
}

/// Only the graph, `limit` commits deep, with the labels of the last full
/// load, compared with `base`: what a "load more" needs — no status, branches, tags or stashes.
pub fn graph_page(
    path: &Path,
    decorations: &Decorations,
    limit: usize,
    include_uncommitted: bool,
    filter: &RefFilter,
    base: &GraphBase,
) -> Result<NewGraph, GitError> {
    let repo = git::repo::open(path)?;
    let graph = git::graph::build(&repo, decorations, limit, include_uncommitted, filter)?;
    Ok(NewGraph::compare(graph, base))
}

/// A loaded diff, ready to show: built off the UI thread, side-by-side rows included.
#[derive(Debug, Clone)]
pub struct LoadedDiff {
    /// The request it answers (its side may have moved, see `diff`).
    pub request: DiffRequest,
    pub file: FileDiff,
    pub rows: Vec<DiffRow>,
    pub image: Option<ImageDiff>,
    pub highlight: Option<DiffHighlight>,
}

/// Load `request`'s diff from the repository at `path`. A working-tree file
/// that just moved between the index and the worktree (staged / unstaged)
/// keeps showing, from its new side. `None`: the file has no changes.
pub fn diff(path: &Path, request: DiffRequest) -> Result<Option<LoadedDiff>, GitError> {
    let repo = git::repo::open(path)?;
    let found = match &request {
        DiffRequest::Unstaged(p) => match git::diff::unstaged_file(&repo, p)? {
            Some(f) => Some((DiffRequest::Unstaged(p.clone()), f)),
            None => git::diff::staged_file(&repo, p)?.map(|f| (DiffRequest::Staged(p.clone()), f)),
        },
        DiffRequest::Staged(p) => match git::diff::staged_file(&repo, p)? {
            Some(f) => Some((DiffRequest::Staged(p.clone()), f)),
            None => git::diff::unstaged_file(&repo, p)?.map(|f| (DiffRequest::Unstaged(p.clone()), f)),
        },
        DiffRequest::Commit { oid, path } => git::diff::commit_file(&repo, oid, path)?.map(|f| (request.clone(), f)),
    };
    // Images get both versions for previews; text gets highlighted.
    match found {
        Some((request, file)) => {
            let image = image_diff(&repo, &request, &file)?;
            let highlight = if image.is_none() && !file.binary && !file.too_large {
                highlight_diff(&repo, &request, &file)
            } else {
                None
            };
            let rows = git::diff::to_side_by_side(&file);
            Ok(Some(LoadedDiff { request, file, rows, image, highlight }))
        }
        None => Ok(None),
    }
}

/// Read one file of `source` for the file browser, highlighted when its language is known.
pub fn open_file(path: &Path, source: &git::tree::TreeSource, rel: String) -> Result<OpenFile, GitError> {
    let repo = git::repo::open(path)?;
    let content = git::tree::read(&repo, source, &rel)?;
    let spans = match &content {
        git::tree::FileContent::Text(text) => crate::syntax::highlight_file(&rel, text.as_bytes()),
        _ => None,
    };
    Ok(OpenFile { path: rel, content, spans })
}

fn side(request: &DiffRequest) -> git::diff::DiffSide<'_> {
    use git::diff::DiffSide;
    match request {
        DiffRequest::Unstaged(_) => DiffSide::Unstaged,
        DiffRequest::Staged(_) => DiffSide::Staged,
        DiffRequest::Commit { oid, .. } => DiffSide::Commit(oid),
    }
}

/// Best effort: a side that can't be read or highlighted just stays uncolored, a big file entirely.
fn highlight_diff(repo: &git2::Repository, request: &DiffRequest, file: &FileDiff) -> Option<DiffHighlight> {
    let (old, new) =
        git::diff::file_versions(repo, side(request), file.old_path.as_deref(), file.new_path.as_deref()).ok()?;
    let too_big = |bytes: &Option<Vec<u8>>| bytes.as_ref().is_some_and(|b| b.len() as u64 > git::changes::MAX_PREVIEW_BYTES);
    if too_big(&old) || too_big(&new) {
        return None;
    }
    let path = file.display_path();
    let side_spans = |bytes: Option<Vec<u8>>| {
        bytes.and_then(|b| crate::syntax::highlight_file(path, &b)).unwrap_or_default()
    };
    let highlight = DiffHighlight { old: side_spans(old), new: side_spans(new) };
    (!highlight.old.is_empty() || !highlight.new.is_empty()).then_some(highlight)
}

/// Both versions of `file` when it's an image, else `None`.
fn image_diff(repo: &git2::Repository, request: &DiffRequest, file: &FileDiff) -> Result<Option<ImageDiff>, GitError> {
    use git::diff::ImageKind;
    let Some(kind) = git::diff::image_kind(file.display_path()) else {
        return Ok(None);
    };
    let (old, new) =
        git::diff::file_versions(repo, side(request), file.old_path.as_deref(), file.new_path.as_deref())?;
    let version = |bytes: Vec<u8>| {
        let dims = match kind {
            ImageKind::Svg => None,
            // Header-only read: the pixel size without decoding the image.
            ImageKind::Raster => image::ImageReader::new(std::io::Cursor::new(&bytes))
                .with_guessed_format()
                .ok()
                .and_then(|r| r.into_dimensions().ok()),
        };
        ImageVersion { data: bytes.into(), dims }
    };
    Ok(Some(ImageDiff {
        kind,
        old: old.map(version),
        new: new.map(version),
    }))
}
