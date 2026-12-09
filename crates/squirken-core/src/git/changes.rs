//! A repository's changes in progress, diffs included, for the workspace's
//! side-by-side changes view (every repository at once, read-only).
//!
//! Heavier than `summary::summarize` (it builds the staged and unstaged
//! patches), so it is read only while that view is shown. Each file's hunks
//! are capped: past `MAX_PREVIEW_LINES` lines only the counts are kept.

use std::path::Path;

use git2::{Delta, Repository};

use super::diff::{self, DiffHunk, FileDiff};
use super::status;
use super::{ChangeKind, Result};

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

/// Read the changes in progress of the repository at (or above) `path`, in one walk of the working tree.
pub fn read(path: &Path) -> Result<RepoChanges> {
    let repo = Repository::discover(path)?;
    let (staged, unstaged) = diff::changes_capped(&repo, MAX_PREVIEW_LINES, MAX_PREVIEW_BYTES)?;
    let mut files = Vec::with_capacity(staged.len() + unstaged.len());
    let mut submodules = None;
    for (diffs, is_staged) in [(staged, true), (unstaged, false)] {
        let mut side: Vec<ChangedFile> = diffs
            .into_iter()
            .filter_map(|(diff, delta)| {
                let change = change_kind(delta, is_staged)?;
                let path = diff.display_path();
                // Like `working_status`: a submodule with only untracked files inside is no change.
                if !is_staged
                    && change == ChangeKind::Modified
                    && status::only_untracked_inside(&repo, &mut submodules, path)
                {
                    return None;
                }
                Some(changed_file(change, is_staged, diff))
            })
            .collect();
        side.sort_by(|a, b| a.path.cmp(&b.path));
        files.extend(side);
    }
    Ok(RepoChanges { files })
}

/// A delta's kind on its side, `None` for what `working_status` leaves out there.
fn change_kind(delta: Delta, staged: bool) -> Option<ChangeKind> {
    Some(match delta {
        Delta::Added if staged => ChangeKind::Added,
        Delta::Untracked | Delta::Added => ChangeKind::Untracked,
        Delta::Modified => ChangeKind::Modified,
        Delta::Deleted => ChangeKind::Deleted,
        Delta::Renamed | Delta::Copied => ChangeKind::Renamed,
        Delta::Typechange => ChangeKind::Typechange,
        Delta::Conflicted if !staged => ChangeKind::Conflicted,
        Delta::Conflicted | Delta::Unmodified | Delta::Ignored | Delta::Unreadable => return None,
    })
}

fn changed_file(change: ChangeKind, staged: bool, diff: FileDiff) -> ChangedFile {
    ChangedFile {
        path: diff.display_path().to_string(),
        change,
        staged,
        additions: diff.additions,
        deletions: diff.deletions,
        binary: diff.binary,
        hunks: diff.hunks,
        too_large: diff.too_large,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;
    use crate::git::{branch, merge, status};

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

    #[test]
    fn kinds_match_the_working_status() {
        let t = TestRepo::new();
        t.commit_file("gone.txt", "x\n", "first");
        t.commit_file("kept.txt", "x\n", "second");
        std::fs::remove_file(t.path().join("gone.txt")).unwrap();
        std::fs::write(t.path().join("added.txt"), "a\n").unwrap();
        status::stage(&t.repo, "added.txt").unwrap();
        std::fs::write(t.path().join("kept.txt"), "y\n").unwrap();
        std::fs::write(t.path().join("new.txt"), "n\n").unwrap();

        let working = status::working_status(&t.repo).unwrap();
        let expected: Vec<_> = [(&working.staged, true), (&working.unstaged, false)]
            .into_iter()
            .flat_map(|(entries, staged)| entries.iter().map(move |e| (e.path.clone(), e.change, staged)))
            .collect();
        let got: Vec<_> = read(t.path()).unwrap().files.into_iter().map(|f| (f.path, f.change, f.staged)).collect();
        assert_eq!(got, expected);
    }

    #[test]
    fn a_conflict_is_listed_once_unstaged() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "base\n", "base");
        let main = t.repo.head().unwrap().shorthand().unwrap().to_string();
        t.branch("topic");
        branch::switch(&t.repo, "topic").unwrap();
        t.commit_file("a.txt", "topic\n", "topic");
        branch::switch(&t.repo, &main).unwrap();
        t.commit_file("a.txt", "main\n", "main");
        let who = crate::git::repo::Identity { name: "M".into(), email: "m@example.com".into() };
        merge::merge(t.path(), "topic", &who, true).unwrap();

        let files = read(t.path()).unwrap().files;
        let kinds: Vec<_> = files.iter().map(|f| (f.path.as_str(), f.change, f.staged)).collect();
        assert_eq!(kinds, vec![("a.txt", ChangeKind::Conflicted, false)]);
    }

    #[test]
    fn a_submodule_with_only_untracked_content_is_left_out() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "a", "init");
        t.commit_submodule("sub");
        std::fs::write(t.workdir().join("sub/stray.txt"), "y").unwrap();
        assert!(read(t.path()).unwrap().files.is_empty());
    }
}
