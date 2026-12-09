//! Structured diffs: turn `git2` patches into owned hunk/line data and align
//! them into side-by-side rows for the two-pane diff view.

use git2::{Diff, DiffOptions, Oid, Repository};

use super::Result;

/// One line within a hunk.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DiffLineKind {
    Context,
    Added,
    Removed,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DiffLine {
    pub kind: DiffLineKind,
    pub old_lineno: Option<u32>,
    pub new_lineno: Option<u32>,
    pub content: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DiffHunk {
    pub header: String,
    pub lines: Vec<DiffLine>,
}

/// A single file's diff.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FileDiff {
    pub old_path: Option<String>,
    pub new_path: Option<String>,
    pub hunks: Vec<DiffHunk>,
    pub binary: bool,
    pub additions: usize,
    pub deletions: usize,
    /// Cut short: past the line cap only the counts are kept, past the byte cap not even those.
    pub too_large: bool,
}

impl FileDiff {
    /// Best path to display for this file.
    pub fn display_path(&self) -> &str {
        self.new_path
            .as_deref()
            .or(self.old_path.as_deref())
            .unwrap_or("(unknown)")
    }
}

/// Diff lines kept per displayed file; a bigger patch shows only its +/- counts.
const MAX_DIFF_LINES: usize = 100_000;
/// A file bigger than this (either side) isn't diffed, nor read whole for previews.
const MAX_DIFF_BYTES: u64 = 16 << 20;

fn default_options() -> DiffOptions {
    let mut opts = DiffOptions::new();
    opts.context_lines(3).include_typechange(true);
    opts
}

/// Unstaged changes: index → working directory. `show_untracked_content` makes
/// brand-new (untracked) files produce a real all-additions patch instead of an
/// empty delta.
pub fn unstaged(repo: &Repository) -> Result<Vec<FileDiff>> {
    unstaged_in(repo, None)
}

/// Staged changes: HEAD tree → index.
pub fn staged(repo: &Repository) -> Result<Vec<FileDiff>> {
    staged_in(repo, None)
}

/// A commit's diff against its first parent (or the empty tree for a root commit).
pub fn commit(repo: &Repository, oid: &str) -> Result<Vec<FileDiff>> {
    commit_in(repo, oid, None)
}

/// One file of [`unstaged`], [`staged`] or [`commit`] (no rename detection, so
/// a file's patch only involves its own path): the diff on screen is built
/// for that path alone rather than for the whole tree (and every untracked
/// file's content) only to keep one file.
pub fn unstaged_file(repo: &Repository, path: &str) -> Result<Option<FileDiff>> {
    Ok(only(unstaged_in(repo, Some(path))?, path))
}

pub fn staged_file(repo: &Repository, path: &str) -> Result<Option<FileDiff>> {
    Ok(only(staged_in(repo, Some(path))?, path))
}

pub fn commit_file(repo: &Repository, oid: &str, path: &str) -> Result<Option<FileDiff>> {
    Ok(only(commit_in(repo, oid, Some(path))?, path))
}

fn only(files: Vec<FileDiff>, path: &str) -> Option<FileDiff> {
    files.into_iter().find(|f| f.display_path() == path)
}

fn options_for(path: Option<&str>) -> DiffOptions {
    let mut opts = default_options();
    if let Some(path) = path {
        opts.pathspec(path).disable_pathspec_match(true);
    }
    opts
}

fn unstaged_in(repo: &Repository, path: Option<&str>) -> Result<Vec<FileDiff>> {
    collect(&unstaged_diff(repo, options_for(path))?)
}

fn staged_in(repo: &Repository, path: Option<&str>) -> Result<Vec<FileDiff>> {
    collect(&staged_diff(repo, options_for(path))?)
}

/// Index → working tree with `opts`, untracked files shown as all-additions patches.
fn unstaged_diff(repo: &Repository, mut opts: DiffOptions) -> Result<Diff<'_>> {
    opts.include_untracked(true).recurse_untracked_dirs(true).show_untracked_content(true);
    Ok(repo.diff_index_to_workdir(None, Some(&mut opts))?)
}

/// HEAD's tree (none when unborn) → index with `opts`.
fn staged_diff(repo: &Repository, mut opts: DiffOptions) -> Result<Diff<'_>> {
    Ok(repo.diff_tree_to_index(head_tree(repo).as_ref(), None, Some(&mut opts))?)
}

fn head_tree(repo: &Repository) -> Option<git2::Tree<'_>> {
    repo.head().ok().and_then(|h| h.peel_to_tree().ok())
}

fn commit_in(repo: &Repository, oid: &str, path: Option<&str>) -> Result<Vec<FileDiff>> {
    collect(&commit_diff(repo, oid, path)?)
}

/// [`commit`] with the +/- counts only: every `hunks` is empty, no line is copied out.
pub fn commit_stats(repo: &Repository, oid: &str) -> Result<Vec<FileDiff>> {
    collect_lines(&commit_diff(repo, oid, None)?, 0)
}

fn commit_diff<'r>(repo: &'r Repository, oid: &str, path: Option<&str>) -> Result<Diff<'r>> {
    let oid = Oid::from_str(oid)?;
    let commit = repo.find_commit(oid)?;
    let new_tree = commit.tree()?;
    let parent_tree = commit.parent(0).ok().and_then(|p| p.tree().ok());
    let mut opts = options_for(path);
    Ok(repo.diff_tree_to_tree(parent_tree.as_ref(), Some(&new_tree), Some(&mut opts))?)
}

/// Which pair of versions a diff compares, to fetch a file's raw contents.
#[derive(Debug, Clone, Copy)]
pub enum DiffSide<'a> {
    /// Index → working tree.
    Unstaged,
    /// HEAD → index.
    Staged,
    /// A commit's first parent → the commit (hex oid).
    Commit(&'a str),
}

/// A file's contents on the old and new side of a diff (`None`: absent there).
pub type Versions = (Option<Vec<u8>>, Option<Vec<u8>>);

/// Raw bytes of a file before and after a diff — for previews of binary
/// content such as images. Either side is `None` when the file doesn't exist
/// there (added / deleted) or is bigger than [`MAX_DIFF_BYTES`] (never read whole).
pub fn file_versions(
    repo: &Repository,
    side: DiffSide<'_>,
    old_path: Option<&str>,
    new_path: Option<&str>,
) -> Result<Versions> {
    use std::path::Path;

    let odb = repo.odb()?;
    // The size from the object header first: a huge blob is never loaded.
    let blob = |id: Oid| -> Result<Option<Vec<u8>>> {
        if odb.read_header(id)?.0 as u64 > MAX_DIFF_BYTES {
            return Ok(None);
        }
        Ok(Some(repo.find_blob(id)?.content().to_vec()))
    };
    let from_tree = |tree: Option<git2::Tree<'_>>, path: Option<&str>| -> Result<Option<Vec<u8>>> {
        let (Some(tree), Some(path)) = (tree, path) else {
            return Ok(None);
        };
        match tree.get_path(Path::new(path)) {
            Ok(entry) => blob(entry.id()),
            Err(_) => Ok(None),
        }
    };
    let from_index = |path: Option<&str>| -> Result<Option<Vec<u8>>> {
        let Some(path) = path else { return Ok(None) };
        match repo.index()?.get_path(Path::new(path), 0) {
            Some(entry) => blob(entry.id),
            None => Ok(None),
        }
    };
    let from_disk = |path: Option<&str>| -> Option<Vec<u8>> {
        let full = repo.workdir()?.join(path?);
        if std::fs::metadata(&full).ok()?.len() > MAX_DIFF_BYTES {
            return None;
        }
        std::fs::read(full).ok()
    };

    Ok(match side {
        DiffSide::Unstaged => (from_index(old_path)?, from_disk(new_path)),
        DiffSide::Staged => (from_tree(head_tree(repo), old_path)?, from_index(new_path)?),
        DiffSide::Commit(oid) => {
            let commit = repo.find_commit(Oid::from_str(oid)?)?;
            let parent = commit.parent(0).ok().and_then(|c| c.tree().ok());
            (from_tree(parent, old_path)?, from_tree(commit.tree().ok(), new_path)?)
        }
    })
}

/// The kind of image a path holds, judged by its extension.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ImageKind {
    /// Decoded by the `image` crate (PNG, JPEG, GIF, WebP, BMP, ICO).
    Raster,
    /// Rendered as vector; also has a meaningful text diff.
    Svg,
}

pub fn image_kind(path: &str) -> Option<ImageKind> {
    let ext = std::path::Path::new(path).extension()?.to_str()?.to_ascii_lowercase();
    match ext.as_str() {
        "png" | "jpg" | "jpeg" | "gif" | "webp" | "bmp" | "ico" => Some(ImageKind::Raster),
        "svg" => Some(ImageKind::Svg),
        _ => None,
    }
}

/// What to do with a single hunk.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum HunkOp {
    /// Copy one hunk of the worktree's changes into the index.
    Stage,
    /// Take one hunk of the staged changes back out of the index.
    Unstage,
    /// Throw away one hunk of the worktree's changes (back to the index).
    Discard,
}

impl HunkOp {
    /// Stage and discard act on the unstaged diff; unstage on the staged one.
    fn on_staged(self) -> bool {
        self == HunkOp::Unstage
    }
}

/// The diff `op` acts on, limited to `path`, built with the same options as
/// the displayed one so hunk boundaries line up. `reverse` flips its direction.
fn hunk_diff<'r>(repo: &'r Repository, path: &str, op: HunkOp, reverse: bool) -> Result<Diff<'r>> {
    let mut opts = options_for(Some(path));
    opts.reverse(reverse);
    if op.on_staged() { staged_diff(repo, opts) } else { unstaged_diff(repo, opts) }
}

/// Stage, unstage or discard hunk `index` of `path`'s unstaged / staged diff,
/// leaving the file's other hunks untouched. `header` is the hunk header the
/// UI showed: if the diff no longer has that hunk at that position (the file
/// changed meanwhile), nothing is applied.
pub fn apply_hunk(repo: &Repository, path: &str, index: usize, header: &str, op: HunkOp) -> Result<()> {
    let diff = hunk_diff(repo, path, op, false)?;
    let shown = collect(&diff)?
        .into_iter()
        .find(|f| f.display_path() == path)
        .and_then(|f| f.hunks.into_iter().nth(index).map(|h| h.header));
    if shown.as_deref() != Some(header) {
        return Err(super::GitError::Message(format!(
            "'{path}' changed since its diff was shown — refresh and try again"
        )));
    }

    // An untracked file's diff is one all-additions hunk, and libgit2 can't
    // apply against an index that lacks the path: that hunk *is* the file, so
    // staging adds it and discarding deletes it.
    let untracked = diff.deltas().any(|d| d.status() == git2::Delta::Untracked);
    if untracked {
        match op {
            HunkOp::Stage => {
                let mut idx = repo.index()?;
                idx.add_path(std::path::Path::new(path))?;
                idx.write()?;
                return Ok(());
            }
            HunkOp::Discard => return super::status::discard(repo, path),
            HunkOp::Unstage => {}
        }
    }

    // Stage applies the hunk forward onto the index. Unstage and discard
    // apply it in reverse — onto the index (index → HEAD) or the worktree
    // (worktree → index). Reversing keeps hunks in order, so `index` holds.
    let (diff, location) = match op {
        HunkOp::Stage => (diff, git2::ApplyLocation::Index),
        HunkOp::Unstage => (hunk_diff(repo, path, op, true)?, git2::ApplyLocation::Index),
        HunkOp::Discard => (hunk_diff(repo, path, op, true)?, git2::ApplyLocation::WorkDir),
    };
    let seen = std::cell::Cell::new(0usize);
    let mut apply = git2::ApplyOptions::new();
    apply.hunk_callback(|_| {
        let n = seen.get();
        seen.set(n + 1);
        n == index
    });
    repo.apply(&diff, location, Some(&mut apply))?;
    Ok(())
}

/// Convert a `git2::Diff` into owned `FileDiff`s with hunk/line detail, within [`MAX_DIFF_LINES`] / [`MAX_DIFF_BYTES`].
fn collect(diff: &Diff) -> Result<Vec<FileDiff>> {
    collect_lines(diff, MAX_DIFF_LINES)
}

/// `collect` keeping the lines of files with at most `max_lines` of them (0: counts only).
fn collect_lines(diff: &Diff, max_lines: usize) -> Result<Vec<FileDiff>> {
    Ok(collect_capped(diff, max_lines, MAX_DIFF_BYTES)?.into_iter().map(|(f, _)| f).collect())
}

/// A file's diff and its delta's status.
pub type CappedDiff = (FileDiff, git2::Delta);

/// [`staged`] then [`unstaged`] for previews, each file flagged (`too_large`) when it was cut short:
/// past `max_lines` diff lines only the counts are kept, past `max_bytes` (either side)
/// not even those — the patch isn't built at all.
pub fn changes_capped(repo: &Repository, max_lines: usize, max_bytes: u64) -> Result<(Vec<CappedDiff>, Vec<CappedDiff>)> {
    let staged = collect_capped(&staged_diff(repo, default_options())?, max_lines, max_bytes)?;
    let unstaged = collect_capped(&unstaged_diff(repo, default_options())?, max_lines, max_bytes)?;
    Ok((staged, unstaged))
}

fn collect_capped(diff: &Diff, max_lines: usize, max_bytes: u64) -> Result<Vec<CappedDiff>> {
    let mut files = Vec::new();
    let deltas = diff.deltas().len();

    for idx in 0..deltas {
        let delta = match diff.get_delta(idx) {
            Some(d) => d,
            None => continue,
        };
        let old_path = delta
            .old_file()
            .path()
            .map(|p| p.to_string_lossy().into_owned());
        let new_path = delta
            .new_file()
            .path()
            .map(|p| p.to_string_lossy().into_owned());

        let mut hunks = Vec::new();
        let mut additions = 0;
        let mut deletions = 0;
        let mut binary = delta.flags().is_binary();
        let status = delta.status();
        let huge = delta.old_file().size().max(delta.new_file().size()) > max_bytes;
        let patch = if huge { None } else { git2::Patch::from_diff(diff, idx)? };
        let mut too_large = huge;
        if let Some(patch) = &patch {
            // Binary content is only detected once the patch has loaded it.
            binary = patch.delta().flags().is_binary();
            let (context, added, removed) = patch.line_stats()?;
            additions = added;
            deletions = removed;
            too_large = context + added + removed > max_lines;
        }

        if huge || too_large {
            // Counts only.
        } else if let Some(patch) = patch {
            let num_hunks = patch.num_hunks();
            for h in 0..num_hunks {
                let (hunk, _) = patch.hunk(h)?;
                let header = String::from_utf8_lossy(hunk.header()).trim_end().to_string();
                let mut lines = Vec::new();
                let line_count = patch.num_lines_in_hunk(h)?;
                for l in 0..line_count {
                    let line = patch.line_in_hunk(h, l)?;
                    let kind = match line.origin() {
                        '+' => DiffLineKind::Added,
                        '-' => DiffLineKind::Removed,
                        ' ' => DiffLineKind::Context,
                        // `=` `>` `<`: "\ No newline at end of file" markers, not lines of the file.
                        _ => continue,
                    };
                    lines.push(DiffLine {
                        kind,
                        old_lineno: line.old_lineno(),
                        new_lineno: line.new_lineno(),
                        content: String::from_utf8_lossy(line.content())
                            .trim_end_matches(['\n', '\r'])
                            .to_string(),
                    });
                }
                hunks.push(DiffHunk { header, lines });
            }
        } else {
            // No textual patch available — treat as binary.
            binary = true;
        }

        files.push((FileDiff { old_path, new_path, hunks, binary, additions, deletions, too_large }, status));
    }
    Ok(files)
}

/// One cell in a side-by-side row.
#[derive(Debug, Clone)]
pub struct SideCell {
    pub lineno: u32,
    pub text: String,
    pub kind: DiffLineKind,
}

/// One row of the two-pane view: an optional old-side and new-side cell.
#[derive(Debug, Clone, Default)]
pub struct SideRow {
    pub left: Option<SideCell>,
    pub right: Option<SideCell>,
}

/// A hunk header row (the `@@ ... @@` separator) in the side-by-side stream.
#[derive(Debug, Clone)]
pub enum DiffRow {
    Header(String),
    Pair(SideRow),
}

/// Flatten a file diff into aligned side-by-side rows. Removed/added runs are
/// paired up line-for-line (old left, new right); context appears on both sides.
pub fn to_side_by_side(file: &FileDiff) -> Vec<DiffRow> {
    let mut rows = Vec::new();
    for hunk in &file.hunks {
        rows.push(DiffRow::Header(hunk.header.clone()));

        let mut pending_removed: Vec<&DiffLine> = Vec::new();
        let mut pending_added: Vec<&DiffLine> = Vec::new();

        let flush = |rows: &mut Vec<DiffRow>,
                     removed: &mut Vec<&DiffLine>,
                     added: &mut Vec<&DiffLine>| {
            let n = removed.len().max(added.len());
            for i in 0..n {
                let left = removed.get(i).map(|l| SideCell {
                    lineno: l.old_lineno.unwrap_or(0),
                    text: l.content.clone(),
                    kind: DiffLineKind::Removed,
                });
                let right = added.get(i).map(|l| SideCell {
                    lineno: l.new_lineno.unwrap_or(0),
                    text: l.content.clone(),
                    kind: DiffLineKind::Added,
                });
                rows.push(DiffRow::Pair(SideRow { left, right }));
            }
            removed.clear();
            added.clear();
        };

        for line in &hunk.lines {
            match line.kind {
                DiffLineKind::Removed => pending_removed.push(line),
                DiffLineKind::Added => pending_added.push(line),
                DiffLineKind::Context => {
                    flush(&mut rows, &mut pending_removed, &mut pending_added);
                    let cell = SideCell {
                        lineno: 0,
                        text: line.content.clone(),
                        kind: DiffLineKind::Context,
                    };
                    rows.push(DiffRow::Pair(SideRow {
                        left: Some(SideCell {
                            lineno: line.old_lineno.unwrap_or(0),
                            ..cell.clone()
                        }),
                        right: Some(SideCell {
                            lineno: line.new_lineno.unwrap_or(0),
                            ..cell
                        }),
                    }));
                }
            }
        }
        flush(&mut rows, &mut pending_removed, &mut pending_added);
    }
    rows
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;
    use std::path::Path;

    #[test]
    fn unstaged_modification_has_hunks() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "line1\nline2\nline3\n", "init");
        std::fs::write(t.workdir().join("a.txt"), "line1\nCHANGED\nline3\n").unwrap();

        let diffs = unstaged(&t.repo).unwrap();
        let file = diffs.iter().find(|f| f.display_path() == "a.txt").unwrap();
        assert!(file.additions >= 1 && file.deletions >= 1);

        let rows = to_side_by_side(file);
        assert!(rows.iter().any(|r| matches!(r, DiffRow::Header(_))));
        // The changed line pairs a removed cell on the left with an added on the right.
        assert!(rows.iter().any(|r| matches!(r, DiffRow::Pair(p)
            if p.left.as_ref().map(|c| c.kind) == Some(DiffLineKind::Removed)
            && p.right.as_ref().map(|c| c.kind) == Some(DiffLineKind::Added))));
    }

    #[test]
    fn no_newline_markers_are_not_lines() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "one\ntwo", "init");
        std::fs::write(t.workdir().join("a.txt"), "one\nTWO").unwrap();
        let file = unstaged(&t.repo).unwrap().remove(0);
        let lines: Vec<_> = file.hunks.iter().flat_map(|h| &h.lines).collect();
        assert!(lines.iter().all(|l| !l.content.contains("No newline")), "{lines:?}");
        assert_eq!(lines.len(), 3, "{lines:?}");
    }

    #[test]
    fn untracked_new_file_shows_additions() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "x\n", "init");
        std::fs::write(t.workdir().join("new.txt"), "a\nb\nc\n").unwrap();

        let diffs = unstaged(&t.repo).unwrap();
        let file = diffs
            .iter()
            .find(|f| f.display_path() == "new.txt")
            .expect("new file present in diff");
        assert!(file.additions >= 3, "all lines counted as additions");
        assert_eq!(file.deletions, 0);

        let rows = to_side_by_side(file);
        assert!(
            rows.iter().any(|r| matches!(r, DiffRow::Pair(p)
                if p.right.as_ref().map(|c| c.kind) == Some(DiffLineKind::Added))),
            "new content shows on the right (added) side",
        );
    }

    #[test]
    fn deleted_file_shows_deletions() {
        let t = TestRepo::new();
        t.commit_file("gone.txt", "a\nb\n", "init");
        std::fs::remove_file(t.workdir().join("gone.txt")).unwrap();

        let diffs = unstaged(&t.repo).unwrap();
        let file = diffs
            .iter()
            .find(|f| f.display_path() == "gone.txt")
            .expect("deleted file present in diff");
        assert!(file.deletions >= 2, "removed lines counted as deletions");
        assert_eq!(file.additions, 0);

        let rows = to_side_by_side(file);
        assert!(
            rows.iter().any(|r| matches!(r, DiffRow::Pair(p)
                if p.left.as_ref().map(|c| c.kind) == Some(DiffLineKind::Removed))),
            "removed content shows on the left side",
        );
    }

    /// A 20-line file with edits at both ends: two separate hunks.
    fn two_hunks(t: &TestRepo) {
        let original: String = (1..=20).map(|i| format!("line{i}\n")).collect();
        t.commit_file("f.txt", &original, "init");
        let edited = original.replace("line2\n", "TOP\n").replace("line19\n", "BOTTOM\n");
        std::fs::write(t.workdir().join("f.txt"), edited).unwrap();
    }

    fn hunks_of(files: Vec<FileDiff>) -> Vec<DiffHunk> {
        files.into_iter().find(|f| f.display_path() == "f.txt").map(|f| f.hunks).unwrap_or_default()
    }

    #[test]
    fn stage_then_unstage_a_single_hunk() {
        let t = TestRepo::new();
        two_hunks(&t);
        let unstaged_hunks = hunks_of(unstaged(&t.repo).unwrap());
        assert_eq!(unstaged_hunks.len(), 2);

        // Stage only the second hunk.
        let header = unstaged_hunks[1].header.clone();
        apply_hunk(&t.repo, "f.txt", 1, &header, HunkOp::Stage).unwrap();
        let staged_hunks = hunks_of(staged(&t.repo).unwrap());
        assert_eq!(staged_hunks.len(), 1);
        assert!(staged_hunks[0].lines.iter().any(|l| l.content == "BOTTOM"));
        let left = hunks_of(unstaged(&t.repo).unwrap());
        assert_eq!(left.len(), 1);
        assert!(left[0].lines.iter().any(|l| l.content == "TOP"));

        // Unstage it again: nothing staged, both hunks unstaged, worktree intact.
        apply_hunk(&t.repo, "f.txt", 0, &staged_hunks[0].header, HunkOp::Unstage).unwrap();
        assert!(hunks_of(staged(&t.repo).unwrap()).is_empty());
        assert_eq!(hunks_of(unstaged(&t.repo).unwrap()).len(), 2);
        let disk = std::fs::read_to_string(t.workdir().join("f.txt")).unwrap();
        assert!(disk.contains("TOP") && disk.contains("BOTTOM"));
    }

    #[test]
    fn discard_a_single_hunk() {
        let t = TestRepo::new();
        two_hunks(&t);
        let hunks = hunks_of(unstaged(&t.repo).unwrap());
        apply_hunk(&t.repo, "f.txt", 0, &hunks[0].header, HunkOp::Discard).unwrap();
        // The top edit is gone from disk; the bottom one survives, unstaged.
        let disk = std::fs::read_to_string(t.workdir().join("f.txt")).unwrap();
        assert!(!disk.contains("TOP") && disk.contains("line2\n"));
        assert!(disk.contains("BOTTOM"));
        assert_eq!(hunks_of(unstaged(&t.repo).unwrap()).len(), 1);
        assert!(hunks_of(staged(&t.repo).unwrap()).is_empty());
    }

    #[test]
    fn discard_hunk_of_untracked_file_deletes_it() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "x\n", "init");
        std::fs::write(t.workdir().join("f.txt"), "a\n").unwrap();
        let header = hunks_of(unstaged(&t.repo).unwrap())[0].header.clone();
        apply_hunk(&t.repo, "f.txt", 0, &header, HunkOp::Discard).unwrap();
        assert!(!t.workdir().join("f.txt").exists());
    }

    #[test]
    fn stale_hunk_is_refused() {
        let t = TestRepo::new();
        two_hunks(&t);
        let err = apply_hunk(&t.repo, "f.txt", 0, "@@ -1,1 +1,1 @@ not shown", HunkOp::Stage);
        assert!(err.is_err());
        assert!(hunks_of(staged(&t.repo).unwrap()).is_empty());
    }

    #[test]
    fn stage_hunk_of_untracked_file() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "x\n", "init");
        std::fs::write(t.workdir().join("f.txt"), "a\nb\n").unwrap();
        let header = hunks_of(unstaged(&t.repo).unwrap())[0].header.clone();
        apply_hunk(&t.repo, "f.txt", 0, &header, HunkOp::Stage).unwrap();
        assert_eq!(hunks_of(staged(&t.repo).unwrap()).len(), 1);
    }

    #[test]
    fn file_versions_for_each_side() {
        let t = TestRepo::new();
        let first = t.commit_file("img.png", "v1", "first");
        let second = t.commit_file("img.png", "v2", "second");
        // Staged v3, then v4 on disk.
        std::fs::write(t.workdir().join("img.png"), "v3").unwrap();
        crate::git::status::stage(&t.repo, "img.png").unwrap();
        std::fs::write(t.workdir().join("img.png"), "v4").unwrap();
        let p = Some("img.png");

        let bytes = |s: &str| Some(s.as_bytes().to_vec());
        assert_eq!(file_versions(&t.repo, DiffSide::Unstaged, p, p).unwrap(), (bytes("v3"), bytes("v4")));
        assert_eq!(file_versions(&t.repo, DiffSide::Staged, p, p).unwrap(), (bytes("v2"), bytes("v3")));
        let s = second.to_string();
        assert_eq!(file_versions(&t.repo, DiffSide::Commit(&s), p, p).unwrap(), (bytes("v1"), bytes("v2")));
        // The root commit has no old side.
        let f = first.to_string();
        assert_eq!(file_versions(&t.repo, DiffSide::Commit(&f), None, p).unwrap(), (None, bytes("v1")));
    }

    #[test]
    fn content_with_nul_bytes_is_binary_on_both_sides() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "x\n", "init");
        std::fs::write(t.workdir().join("blob.dat"), b"a\0b\0c").unwrap();
        crate::git::status::stage(&t.repo, "blob.dat").unwrap();
        std::fs::write(t.workdir().join("blob.dat"), b"a\0b\0d").unwrap();

        for file in [staged_file(&t.repo, "blob.dat"), unstaged_file(&t.repo, "blob.dat")] {
            let file = file.unwrap().expect("changed");
            assert!(file.binary, "{file:?}");
            assert!(file.hunks.is_empty());
        }
    }

    #[test]
    fn file_versions_skip_sides_past_the_byte_cap() {
        let t = TestRepo::new();
        let big = "x".repeat(MAX_DIFF_BYTES as usize + 1);
        t.commit_file("big.txt", &big, "big");
        std::fs::write(t.workdir().join("big.txt"), &big[1..]).unwrap();
        let p = Some("big.txt");
        let (old, new) = file_versions(&t.repo, DiffSide::Unstaged, p, p).unwrap();
        assert_eq!((old, new.map(|n| n.len())), (None, Some(MAX_DIFF_BYTES as usize)));
        let file = unstaged_file(&t.repo, "big.txt").unwrap().unwrap();
        assert!(file.hunks.is_empty() && file.additions == 0, "not diffed");
    }

    #[test]
    fn image_kinds_by_extension() {
        assert_eq!(image_kind("a/logo.PNG"), Some(ImageKind::Raster));
        assert_eq!(image_kind("icon.svg"), Some(ImageKind::Svg));
        assert_eq!(image_kind("main.rs"), None);
        assert_eq!(image_kind("Makefile"), None);
    }

    #[test]
    fn commit_diff_against_parent() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "v1\n", "first");
        let second = t.commit_file("a.txt", "v2\n", "second");
        let diffs = commit(&t.repo, &second.to_string()).unwrap();
        assert_eq!(diffs.len(), 1);
        assert_eq!(diffs[0].display_path(), "a.txt");
    }

    #[test]
    fn one_file_diffs_match_the_whole_tree_ones() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "v1\n", "first");
        t.commit_file("b.txt", "v1\n", "second");
        let third = t.commit_file("a.txt", "v2\n", "third");
        std::fs::write(t.path().join("a.txt"), "v3\n").unwrap();
        std::fs::create_dir(t.path().join("new")).unwrap();
        std::fs::write(t.path().join("new/c.txt"), "fresh\n").unwrap();
        std::fs::write(t.path().join("b.txt"), "v2\n").unwrap();
        let mut index = t.repo.index().unwrap();
        index.add_path(Path::new("b.txt")).unwrap();
        index.write().unwrap();

        let pick = |files: Vec<FileDiff>, p: &str| files.into_iter().find(|f| f.display_path() == p);
        for p in ["a.txt", "new/c.txt", "b.txt"] {
            assert_eq!(unstaged_file(&t.repo, p).unwrap(), pick(unstaged(&t.repo).unwrap(), p), "unstaged {p}");
            assert_eq!(staged_file(&t.repo, p).unwrap(), pick(staged(&t.repo).unwrap(), p), "staged {p}");
        }
        assert!(unstaged_file(&t.repo, "new/c.txt").unwrap().is_some());
        assert!(staged_file(&t.repo, "b.txt").unwrap().is_some());
        // A path prefix is not a match.
        assert_eq!(unstaged_file(&t.repo, "new").unwrap(), None);
        let oid = third.to_string();
        assert_eq!(commit_file(&t.repo, &oid, "a.txt").unwrap(), pick(commit(&t.repo, &oid).unwrap(), "a.txt"));
        assert_eq!(commit_file(&t.repo, &oid, "b.txt").unwrap(), None);
    }
}
