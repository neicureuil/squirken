//! Linked worktrees: list, add, remove and prune them (`git worktree`).

use std::path::{Path, PathBuf};

use git2::{Repository, WorktreeAddOptions, WorktreePruneOptions};

use super::{branch, canonical, status, GitError, Result};

/// One working tree of the repository: the main one or a linked one.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WorktreeInfo {
    /// The linked worktree's name under `.git/worktrees`; `None` for the main one.
    pub name: Option<String>,
    pub path: PathBuf,
    /// The checked out branch's short name; `None` when detached.
    pub branch: Option<String>,
    pub head: Option<String>,
    /// Its folder is gone: `prune` would drop it.
    pub prunable: bool,
    /// The worktree `repo` was opened from.
    pub current: bool,
}

/// Every worktree, the main one first, then the linked ones by name.
pub fn list(repo: &Repository) -> Result<Vec<WorktreeInfo>> {
    let current = repo.workdir().map(canonical);
    let mut out = Vec::new();
    let main = Repository::open(repo.commondir())?;
    if let Some(workdir) = main.workdir() {
        let path = canonical(workdir);
        out.push(describe(None, &main, path.clone(), current.as_ref() == Some(&path)));
    }
    for name in names(repo)? {
        // A broken entry is skipped: it mustn't keep the repository from opening.
        let Ok(wt) = repo.find_worktree(&name) else { continue };
        let path = canonical(wt.path());
        let prunable = wt.is_prunable(None).unwrap_or(false);
        let is_current = current.as_ref() == Some(&path);
        match Repository::open_from_worktree(&wt).ok().filter(|_| !prunable) {
            Some(wrepo) => out.push(describe(Some(name), &wrepo, path, is_current)),
            None => out.push(WorktreeInfo { name: Some(name), path, branch: None, head: None, prunable, current: is_current }),
        }
    }
    Ok(out)
}

fn describe(name: Option<String>, repo: &Repository, path: PathBuf, current: bool) -> WorktreeInfo {
    let head = repo.head().ok();
    let branch = head.as_ref().filter(|h| h.is_branch()).and_then(|h| h.shorthand().ok().map(str::to_owned));
    let head = head.and_then(|h| h.target()).map(|oid| oid.to_string());
    WorktreeInfo { name, path, branch, head, prunable: false, current }
}

/// The linked worktrees' names, sorted.
fn names(repo: &Repository) -> Result<Vec<String>> {
    let mut names = Vec::new();
    for name in repo.worktrees()?.iter() {
        names.extend(name?.map(str::to_owned));
    }
    names.sort();
    Ok(names)
}

/// Check out `branch` in a new worktree at `path`, creating the branch at `new_from` first when given.
pub fn add(repo: &Repository, path: &Path, name: &str, new_from: Option<&str>) -> Result<()> {
    let name = name.trim();
    if path.exists() {
        return Err(GitError::Message(format!("'{}' already exists", path.display())));
    }
    if let Some(other) = list(repo)?.into_iter().find(|w| w.branch.as_deref() == Some(name)) {
        return Err(GitError::Message(format!(
            "branch '{name}' is already checked out in '{}'",
            other.path.display()
        )));
    }
    if let Some(rev) = new_from {
        branch::create_at(repo, name, rev)?;
    }
    let added = add_checked_out(repo, path, name);
    if added.is_err() && new_from.is_some() {
        let _ = branch::delete(repo, name);
    }
    added
}

fn add_checked_out(repo: &Repository, path: &Path, branch: &str) -> Result<()> {
    if let Some(parent) = path.parent() {
        std::fs::create_dir_all(parent)?;
    }
    let reference = repo.find_reference(&format!("refs/heads/{branch}"))?;
    let mut opts = WorktreeAddOptions::new();
    opts.reference(Some(&reference));
    repo.worktree(&free_name(repo, path)?, path, Some(&opts))?;
    Ok(())
}

/// The folder's name, suffixed when another worktree already took it.
fn free_name(repo: &Repository, path: &Path) -> Result<String> {
    let base: String = path
        .file_name()
        .and_then(|n| n.to_str())
        .unwrap_or("worktree")
        .chars()
        .map(|c| if c.is_ascii_alphanumeric() || c == '-' || c == '_' || c == '.' { c } else { '-' })
        .collect();
    let taken = names(repo)?;
    let mut name = base.clone();
    let mut n = 2;
    while taken.contains(&name) {
        name = format!("{base}-{n}");
        n += 1;
    }
    Ok(name)
}

/// Delete the linked worktree `name` and its folder; one with local changes only when `force`.
pub fn remove(repo: &Repository, name: &str, force: bool) -> Result<()> {
    let wt = repo.find_worktree(name)?;
    if !wt.is_prunable(None)? {
        if repo.workdir().map(canonical) == Some(canonical(wt.path())) {
            return Err(GitError::Message("can't remove the worktree that is open".into()));
        }
        let wrepo = Repository::open_from_worktree(&wt)?;
        if !force && !status::working_status(&wrepo)?.is_clean() {
            return Err(GitError::Message(format!("worktree '{name}' has uncommitted changes")));
        }
    }
    let mut opts = WorktreePruneOptions::new();
    opts.valid(true).working_tree(true);
    wt.prune(Some(&mut opts))?;
    Ok(())
}

/// Forget the worktrees whose folder is gone.
pub fn prune(repo: &Repository) -> Result<()> {
    for name in names(repo)? {
        let wt = repo.find_worktree(&name)?;
        if wt.is_prunable(None)? {
            wt.prune(None)?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    /// A repository with `feature` checked out in the linked worktree `folder`.
    fn feature_worktree(folder: &str) -> (TestRepo, tempfile::TempDir, PathBuf) {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "init");
        t.branch("feature");
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join(folder);
        add(&t.repo, &path, "feature", None).unwrap();
        (t, dir, path)
    }

    fn linked(t: &TestRepo) -> Vec<WorktreeInfo> {
        list(&t.repo).unwrap().into_iter().filter(|w| w.name.is_some()).collect()
    }

    #[test]
    fn lists_the_main_worktree_alone() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "init");
        let all = list(&t.repo).unwrap();
        assert_eq!(all.len(), 1);
        assert_eq!(all[0].path, canonical(t.path()));
        assert!(all[0].current && all[0].name.is_none());
    }

    #[test]
    fn adds_an_existing_branch() {
        let (t, _dir, path) = feature_worktree("repo-feature");

        let wts = linked(&t);
        assert_eq!(wts.len(), 1);
        assert_eq!(wts[0].name.as_deref(), Some("repo-feature"));
        assert_eq!(wts[0].branch.as_deref(), Some("feature"));
        assert_eq!(wts[0].path, canonical(&path));
        assert!(!wts[0].prunable && !wts[0].current);
        assert!(path.join("a.txt").exists());
    }

    #[test]
    fn adds_a_new_branch_from_a_commit() {
        let t = TestRepo::new();
        let first = t.commit_file("a.txt", "1", "init");
        t.commit_file("a.txt", "2", "second");
        let dir = tempfile::tempdir().unwrap();
        add(&t.repo, &dir.path().join("wt"), "topic", Some(&first.to_string())).unwrap();

        let wts = linked(&t);
        assert_eq!(wts[0].branch.as_deref(), Some("topic"));
        assert_eq!(wts[0].head, Some(first.to_string()));
    }

    #[test]
    fn refuses_a_branch_checked_out_elsewhere() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "init");
        let head = t.repo.head().unwrap().shorthand().unwrap().to_owned();
        let dir = tempfile::tempdir().unwrap();
        let err = add(&t.repo, &dir.path().join("wt"), &head, None).unwrap_err();
        assert!(err.to_string().contains("already checked out"), "{err}");
    }

    #[test]
    fn a_failed_add_drops_the_new_branch() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "init");
        let err = add(&t.repo, &t.path().join("a.txt/wt"), "topic", Some("HEAD"));
        assert!(err.is_err());
        assert!(t.repo.find_branch("topic", git2::BranchType::Local).is_err());
    }

    #[test]
    fn remove_refuses_local_changes_unless_forced() {
        let (t, _dir, path) = feature_worktree("wt");
        std::fs::write(path.join("a.txt"), "changed").unwrap();

        let err = remove(&t.repo, "wt", false).unwrap_err();
        assert!(err.to_string().contains("uncommitted changes"), "{err}");
        remove(&t.repo, "wt", true).unwrap();
        assert!(linked(&t).is_empty());
        assert!(!path.exists());
    }

    #[test]
    fn prunes_a_worktree_whose_folder_is_gone() {
        let (t, _dir, path) = feature_worktree("wt");
        std::fs::remove_dir_all(&path).unwrap();

        assert!(linked(&t)[0].prunable);
        prune(&t.repo).unwrap();
        assert!(linked(&t).is_empty());
    }

    #[test]
    fn a_linked_worktree_lists_itself_as_current() {
        let (_t, _dir, path) = feature_worktree("wt");

        let wrepo = Repository::open(&path).unwrap();
        let all = list(&wrepo).unwrap();
        assert_eq!(all.len(), 2);
        assert!(!all[0].current && all[1].current);
    }
}
