//! Working-tree status: what's staged, what isn't, and stage/unstage/discard.

use std::path::Path;

use git2::{Repository, Status, StatusOptions};

use super::{ChangeKind, Result};

/// A single changed path in the working tree or index.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StatusEntry {
    pub path: String,
    pub change: ChangeKind,
}

/// The full working-tree status, split the way the UI presents it.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct WorkingStatus {
    pub staged: Vec<StatusEntry>,
    pub unstaged: Vec<StatusEntry>,
}

impl WorkingStatus {
    pub fn is_clean(&self) -> bool {
        self.staged.is_empty() && self.unstaged.is_empty()
    }

    pub fn total_changes(&self) -> usize {
        self.staged.len() + self.unstaged.len()
    }
}

/// Compute the working-tree status, classifying each path into staged and/or
/// unstaged buckets (a path can appear in both when it has mixed changes).
pub fn working_status(repo: &Repository) -> Result<WorkingStatus> {
    let mut opts = StatusOptions::new();
    // No rename detection: libgit2 files a rename under its *old* path only,
    // so the new file would vanish from the list and staging that entry would
    // only record the deletion. Each side stays its own entry (a deletion and
    // an addition), staged and unstaged independently.
    opts.include_untracked(true).recurse_untracked_dirs(true);

    let statuses = repo.statuses(Some(&mut opts))?;
    let mut out = WorkingStatus::default();

    for entry in statuses.iter() {
        let s = entry.status();
        // Lossy like diff.rs: a non-UTF-8 path shows, but can't be staged back by that name.
        let path = String::from_utf8_lossy(entry.path_bytes()).into_owned();
        if path.is_empty() {
            continue;
        }

        if let Some(change) = staged_change(s) {
            out.staged.push(StatusEntry {
                path: path.clone(),
                change,
            });
        }
        if let Some(change) = unstaged_change(s) {
            out.unstaged.push(StatusEntry { path, change });
        }
    }

    out.staged.sort_by(|a, b| a.path.cmp(&b.path));
    out.unstaged.sort_by(|a, b| a.path.cmp(&b.path));
    Ok(out)
}

fn staged_change(s: Status) -> Option<ChangeKind> {
    if s.contains(Status::INDEX_NEW) {
        Some(ChangeKind::Added)
    } else if s.contains(Status::INDEX_MODIFIED) {
        Some(ChangeKind::Modified)
    } else if s.contains(Status::INDEX_DELETED) {
        Some(ChangeKind::Deleted)
    } else if s.contains(Status::INDEX_RENAMED) {
        Some(ChangeKind::Renamed)
    } else if s.contains(Status::INDEX_TYPECHANGE) {
        Some(ChangeKind::Typechange)
    } else {
        None
    }
}

fn unstaged_change(s: Status) -> Option<ChangeKind> {
    if s.contains(Status::CONFLICTED) {
        Some(ChangeKind::Conflicted)
    } else if s.contains(Status::WT_NEW) {
        Some(ChangeKind::Untracked)
    } else if s.contains(Status::WT_MODIFIED) {
        Some(ChangeKind::Modified)
    } else if s.contains(Status::WT_DELETED) {
        Some(ChangeKind::Deleted)
    } else if s.contains(Status::WT_RENAMED) {
        Some(ChangeKind::Renamed)
    } else if s.contains(Status::WT_TYPECHANGE) {
        Some(ChangeKind::Typechange)
    } else {
        None
    }
}

/// Stage a path: add it to the index (or stage its deletion).
pub fn stage(repo: &Repository, path: &str) -> Result<()> {
    let mut index = repo.index()?;
    let p = Path::new(path);
    // `add_path` fails for a deleted file; fall back to recording removal.
    // `symlink_metadata`, not `exists`: a dangling tracked symlink is still there to stage.
    if repo.workdir().is_some_and(|w| std::fs::symlink_metadata(w.join(p)).is_ok()) {
        index.add_path(p)?;
    } else {
        index.remove_path(p)?;
    }
    index.write()?;
    Ok(())
}

/// Unstage a path: reset the index entry back to its HEAD version.
pub fn unstage(repo: &Repository, path: &str) -> Result<()> {
    match repo.head() {
        Ok(head) => {
            let commit = head.peel_to_commit()?;
            repo.reset_default(Some(commit.as_object()), [path])?;
        }
        // No commits yet: unstaging just removes the index entry.
        Err(_) => {
            let mut index = repo.index()?;
            index.remove_path(Path::new(path))?;
            index.write()?;
        }
    }
    Ok(())
}

/// Discard unstaged changes to a path by checking out its index version.
/// For untracked files this deletes the file from the working tree.
pub fn discard(repo: &Repository, path: &str) -> Result<()> {
    let in_index = {
        let index = repo.index()?;
        index.get_path(Path::new(path), 0).is_some()
    };

    if in_index {
        let mut checkout = git2::build::CheckoutBuilder::new();
        checkout.path(path).force().update_index(false);
        repo.checkout_index(None, Some(&mut checkout))?;
    } else if let Some(workdir) = repo.workdir() {
        let full = workdir.join(path);
        if full.exists() {
            std::fs::remove_file(full)?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    #[test]
    fn untracked_then_staged() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "x", "init");
        std::fs::write(t.workdir().join("new.txt"), "data").unwrap();

        let st = working_status(&t.repo).unwrap();
        assert!(st.unstaged.iter().any(|e| e.path == "new.txt"
            && e.change == ChangeKind::Untracked));

        stage(&t.repo, "new.txt").unwrap();
        let st = working_status(&t.repo).unwrap();
        assert!(st.staged.iter().any(|e| e.path == "new.txt"));

        unstage(&t.repo, "new.txt").unwrap();
        let st = working_status(&t.repo).unwrap();
        assert!(st.staged.is_empty());
    }

    #[cfg(unix)]
    #[test]
    fn dangling_symlink_is_staged_not_deleted() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "x", "init");
        std::os::unix::fs::symlink("missing-target", t.workdir().join("link")).unwrap();
        stage(&t.repo, "link").unwrap();
        let entry = t.repo.index().unwrap().get_path(Path::new("link"), 0).expect("staged");
        assert_eq!(entry.mode, 0o120000);
    }

    #[test]
    fn discard_reverts_modification() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "original", "init");
        std::fs::write(t.workdir().join("a.txt"), "changed").unwrap();
        assert!(!working_status(&t.repo).unwrap().is_clean());

        discard(&t.repo, "a.txt").unwrap();
        let contents = std::fs::read_to_string(t.workdir().join("a.txt")).unwrap();
        assert_eq!(contents, "original");
    }
}
