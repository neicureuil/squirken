//! A repository's changes in progress, diffs included, for the workspace's
//! side-by-side changes view (every repository at once, read-only).
//!
//! Heavier than `summary::summarize` (it builds the staged and unstaged
//! patches), so it is read only while that view is shown. Each file's hunks
//! are capped: past `MAX_PREVIEW_LINES` lines only the counts are kept.

use std::path::Path;

use git2::Repository;

use super::diff::{self, DiffHunk, FileDiff};
use super::{ChangeKind, Result, status};

/// Diff lines kept per file; a bigger file shows only its +/- counts.
pub const MAX_PREVIEW_LINES: usize = 1500;
/// A file bigger than this (either side) isn't diffed at all: no counts either.
pub const MAX_PREVIEW_BYTES: u64 = 1 << 20;

/// One changed path on one side (staged or not). A path with both staged and
/// unstaged changes appears twice.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ChangedFile {
    pub path: String,
    pub change: ChangeKind,
    pub staged: bool,
    pub additions: usize,
    pub deletions: usize,
    pub binary: bool,
    /// The patch, empty when binary, unchanged content or `too_large`.
    pub hunks: Vec<DiffHunk>,
    /// The patch exceeded `MAX_PREVIEW_LINES` (counts kept) or the file `MAX_PREVIEW_BYTES` (no counts).
    pub too_large: bool,
}

/// Every changed file of a working tree, staged first, each list by path.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct RepoChanges {
    pub files: Vec<ChangedFile>,
}

impl RepoChanges {
    pub fn additions(&self) -> usize {
        self.files.iter().map(|f| f.additions).sum()
    }

    pub fn deletions(&self) -> usize {
        self.files.iter().map(|f| f.deletions).sum()
    }
}

/// Read the changes in progress of the repository at (or above) `path`.
pub fn read(path: &Path) -> Result<RepoChanges> {
    let repo = Repository::discover(path)?;
    let working = status::working_status(&repo)?;
    if working.is_clean() {
        return Ok(RepoChanges::default());
    }
    let (staged, unstaged) = diff::changes_capped(
        &repo,
        !working.staged.is_empty(),
        !working.unstaged.is_empty(),
        MAX_PREVIEW_LINES,
        MAX_PREVIEW_BYTES,
    )?;

    let mut files = Vec::with_capacity(working.total_changes());
    for (entries, diffs, is_staged) in [(&working.staged, staged, true), (&working.unstaged, unstaged, false)] {
        let mut diffs: std::collections::HashMap<String, (FileDiff, bool)> =
            diffs.into_iter().map(|d| (d.0.display_path().to_string(), d)).collect();
        for entry in entries {
            files.push(changed_file(&entry.path, entry.change, is_staged, diffs.remove(&entry.path)));
        }
    }
    Ok(RepoChanges { files })
}

fn changed_file(path: &str, change: ChangeKind, staged: bool, diff: Option<(FileDiff, bool)>) -> ChangedFile {
    let Some((diff, too_large)) = diff else {
        return ChangedFile {
            path: path.to_string(),
            change,
            staged,
            additions: 0,
            deletions: 0,
            binary: false,
            hunks: Vec::new(),
            too_large: false,
        };
    };
    ChangedFile {
        path: path.to_string(),
        change,
        staged,
        additions: diff.additions,
        deletions: diff.deletions,
        binary: diff.binary,
        hunks: diff.hunks,
        too_large,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    #[test]
    fn clean_repo_has_no_changes() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "one\n", "first");
        assert!(read(t.path()).unwrap().files.is_empty());
    }

    #[test]
    fn lists_staged_and_unstaged_with_their_patches() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "one\n", "first");
        std::fs::write(t.path().join("a.txt"), "one\ntwo\n").unwrap();
        std::fs::write(t.path().join("new.txt"), "x\n").unwrap();
        let repo = Repository::open(t.path()).unwrap();
        status::stage(&repo, "a.txt").unwrap();
        std::fs::write(t.path().join("a.txt"), "one\ntwo\nthree\n").unwrap();

        let changes = read(t.path()).unwrap();
        let summary: Vec<_> =
            changes.files.iter().map(|f| (f.path.as_str(), f.staged, f.additions, f.deletions)).collect();
        assert_eq!(summary, vec![("a.txt", true, 1, 0), ("a.txt", false, 1, 0), ("new.txt", false, 1, 0)]);
        assert!(changes.files.iter().all(|f| !f.hunks.is_empty() && !f.too_large));
        assert_eq!(changes.additions(), 3);
    }

    #[test]
    fn huge_patches_keep_only_their_counts() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "one\n", "first");
        let big: String = (0..MAX_PREVIEW_LINES + 10).map(|i| format!("line {i}\n")).collect();
        std::fs::write(t.path().join("big.txt"), big).unwrap();

        let changes = read(t.path()).unwrap();
        let f = &changes.files[0];
        assert!(f.too_large);
        assert!(f.hunks.is_empty());
        assert_eq!(f.additions, MAX_PREVIEW_LINES + 10);
    }

    #[test]
    fn files_over_the_byte_cap_are_not_diffed() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "one\n", "first");
        let line = "x".repeat(1023) + "\n";
        std::fs::write(t.path().join("huge.txt"), line.repeat(1100)).unwrap();
        let f = &read(t.path()).unwrap().files[0];
        assert!(f.too_large && f.hunks.is_empty());
        assert_eq!(f.additions, 0, "not even counted");
    }
}
