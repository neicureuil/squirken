//! Lightweight per-repository health check for the workspace overview, plus
//! discovery of repositories under a folder.
//!
//! `summarize` is deliberately cheaper than a full repo load: no graph walk, no
//! branch list — just HEAD, ahead/behind against its upstream, a change count
//! (untracked dirs are not recursed) and the tip commit.

use std::path::{Path, PathBuf};

use git2::{Repository, RepositoryState, StatusOptions};

use super::Result;

/// How deep `scan` descends below the chosen folder looking for repositories.
pub const SCAN_DEPTH: usize = 3;

/// The depth of a deep scan: no limit in practice, only a guard against
/// pathological trees.
pub const DEEP_SCAN_DEPTH: usize = 32;

/// Directories never worth descending into while scanning.
const SCAN_SKIP: [&str; 4] = ["node_modules", "target", "vendor", "build"];

/// The at-a-glance state of one repository in a workspace.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RepoSummary {
    pub path: PathBuf,
    pub name: String,
    /// Short name of the checked-out branch, `None` when detached or unborn.
    pub head_branch: Option<String>,
    pub detached: bool,
    /// Whether the checked-out branch tracks an upstream.
    pub has_upstream: bool,
    pub ahead: usize,
    pub behind: usize,
    /// Distinct paths with staged and/or unstaged changes (incl. untracked).
    pub changes: usize,
    pub conflicts: usize,
    /// An operation left in progress (merge, rebase, …), if any.
    pub operation: Option<&'static str>,
    /// Tip commit summary and author time (epoch seconds), if any commit exists.
    pub last_summary: Option<String>,
    pub last_time: Option<i64>,
}

impl RepoSummary {
    /// Needs attention: a conflict or an interrupted operation.
    pub fn is_blocked(&self) -> bool {
        self.conflicts > 0 || self.operation.is_some()
    }
}

/// Summarize the repository at (or above) `path`.
pub fn summarize(path: &Path) -> Result<RepoSummary> {
    let repo = Repository::discover(path)?;
    let workdir = super::canonical(repo.workdir().unwrap_or_else(|| repo.path()));
    let name = workdir
        .file_name()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_else(|| "repository".to_string());

    let head = repo.head().ok();
    let detached = repo.head_detached().unwrap_or(false);
    let head_branch = match &head {
        Some(h) if !detached => h.shorthand().ok().map(str::to_string),
        _ => None,
    };

    let (has_upstream, ahead, behind) = upstream_counts(&repo, head_branch.as_deref());

    let mut opts = StatusOptions::new();
    opts.include_untracked(true).recurse_untracked_dirs(false).exclude_submodules(true);
    let statuses = repo.statuses(Some(&mut opts))?;
    let changes = statuses.len();
    let conflicts = statuses
        .iter()
        .filter(|e| e.status().is_conflicted())
        .count();

    let tip = head.as_ref().and_then(|h| h.peel_to_commit().ok());
    let last_summary = tip
        .as_ref()
        .and_then(|c| c.summary().ok().flatten().map(str::to_string));
    let last_time = tip.as_ref().map(|c| c.author().when().seconds());

    Ok(RepoSummary {
        path: workdir,
        name,
        head_branch,
        detached,
        has_upstream,
        ahead,
        behind,
        changes,
        conflicts,
        operation: operation_label(repo.state()),
        last_summary,
        last_time,
    })
}

/// (has upstream, ahead, behind) for the local `branch`.
fn upstream_counts(repo: &Repository, branch: Option<&str>) -> (bool, usize, usize) {
    let Some(name) = branch else {
        return (false, 0, 0);
    };
    let Ok(local) = repo.find_branch(name, git2::BranchType::Local) else {
        return (false, 0, 0);
    };
    let Ok(upstream) = local.upstream() else {
        return (false, 0, 0);
    };
    match (local.get().target(), upstream.get().target()) {
        (Some(l), Some(u)) => {
            let (a, b) = super::branch::ahead_behind(repo, l, u).unwrap_or((0, 0));
            (true, a, b)
        }
        _ => (true, 0, 0),
    }
}

fn operation_label(state: RepositoryState) -> Option<&'static str> {
    match state {
        RepositoryState::Clean => None,
        RepositoryState::Merge => Some("Merge in progress"),
        RepositoryState::Revert | RepositoryState::RevertSequence => Some("Revert in progress"),
        RepositoryState::CherryPick | RepositoryState::CherryPickSequence => {
            Some("Cherry-pick in progress")
        }
        RepositoryState::Bisect => Some("Bisect in progress"),
        RepositoryState::Rebase
        | RepositoryState::RebaseInteractive
        | RepositoryState::RebaseMerge => Some("Rebase in progress"),
        RepositoryState::ApplyMailbox | RepositoryState::ApplyMailboxOrRebase => {
            Some("Apply in progress")
        }
    }
}

/// Find git working trees at or below `root`, up to `depth` levels down. A
/// repository's own subfolders are not searched (submodules aside, nested repos
/// are rare and would just clutter the list). Hidden and build dirs are skipped,
/// and symlinked dirs are not followed (`DirEntry::file_type` doesn't follow
/// links), so a link cycle can't loop.
pub fn scan(root: &Path, depth: usize) -> Vec<PathBuf> {
    let mut found = Vec::new();
    scan_into(root, depth, &mut found);
    found.sort();
    found
}

fn scan_into(dir: &Path, depth: usize, found: &mut Vec<PathBuf>) {
    if dir.join(".git").exists() {
        found.push(dir.to_path_buf());
        return;
    }
    if depth == 0 {
        return;
    }
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let Ok(kind) = entry.file_type() else {
            continue;
        };
        if !kind.is_dir() {
            continue;
        }
        let name = entry.file_name();
        let name = name.to_string_lossy();
        if name.starts_with('.') || SCAN_SKIP.contains(&name.as_ref()) {
            continue;
        }
        scan_into(&entry.path(), depth - 1, found);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    #[test]
    fn summarize_clean_then_dirty() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "one", "first commit");

        let s = summarize(t.path()).unwrap();
        assert!(s.head_branch.is_some());
        assert!(!s.detached);
        assert!(!s.has_upstream);
        assert_eq!(s.changes, 0);
        assert_eq!(s.last_summary.as_deref(), Some("first commit"));
        assert!(!s.is_blocked());

        std::fs::write(t.path().join("a.txt"), "two").unwrap();
        std::fs::write(t.path().join("new.txt"), "x").unwrap();
        let s = summarize(t.path()).unwrap();
        assert_eq!(s.changes, 2);
        assert_eq!(s.conflicts, 0);
    }

    #[test]
    fn submodules_are_not_counted_as_changes() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "one", "first");
        t.commit_submodule("sub");
        std::fs::write(t.path().join("sub/stray.txt"), "x").unwrap();
        assert_eq!(summarize(t.path()).unwrap().changes, 0);
    }

    #[test]
    fn summarize_unborn_repo() {
        let t = TestRepo::new();
        let s = summarize(t.path()).unwrap();
        assert_eq!(s.last_summary, None);
        assert_eq!(s.ahead, 0);
    }

    #[test]
    fn scan_finds_nested_repos_and_skips_their_insides() {
        let root = tempfile::tempdir().unwrap();
        let a = root.path().join("a");
        let b = root.path().join("group").join("b");
        let hidden = root.path().join(".cache").join("c");
        for dir in [&a, &b, &hidden] {
            std::fs::create_dir_all(dir).unwrap();
            Repository::init(dir).unwrap();
        }
        // A repo nested inside `a` is not reported separately.
        let inner = a.join("inner");
        std::fs::create_dir_all(&inner).unwrap();
        Repository::init(&inner).unwrap();

        let found = scan(root.path(), SCAN_DEPTH);
        assert_eq!(found, vec![a, b]);
    }

    #[test]
    fn deep_scan_finds_repos_past_the_default_depth() {
        let root = tempfile::tempdir().unwrap();
        let deep = root.path().join("a").join("b").join("c").join("d").join("repo");
        std::fs::create_dir_all(&deep).unwrap();
        Repository::init(&deep).unwrap();

        assert!(scan(root.path(), SCAN_DEPTH).is_empty());
        assert_eq!(scan(root.path(), DEEP_SCAN_DEPTH), vec![deep]);
    }
}
