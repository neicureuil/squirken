//! Read-only browsing of a commit's files or of the working tree's (tracked, plus untracked not ignored).

use std::collections::HashSet;
use std::path::Path;

use git2::{ObjectType, Oid, Repository, Tree, TreeWalkMode, TreeWalkResult};

use super::repo::workdir;
use super::status::WorkingStatus;
use super::worktree::{self, MAX_EDIT_BYTES};
use super::{ChangeKind, Result};

/// The index mode of a submodule (a commit, not a file).
const GITLINK_MODE: u32 = 0o160000;

/// Which version of the files to browse.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum TreeSource {
    WorkingTree,
    /// A commit (hex oid).
    Commit(String),
}

/// A file's contents as shown by the file browser.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum FileContent {
    Text(String),
    /// Holds a NUL byte or isn't UTF-8.
    Binary,
    /// Bigger than `MAX_EDIT_BYTES` (its size in bytes).
    TooLarge(u64),
}

/// Every file path of `source`, sorted; `status` (the working tree's, already read) spares a second status walk.
pub fn list(repo: &Repository, source: &TreeSource, status: &WorkingStatus) -> Result<Vec<String>> {
    let mut paths = match source {
        TreeSource::Commit(oid) => tree_paths(&commit_tree(repo, oid)?)?,
        TreeSource::WorkingTree => working_paths(repo, status)?,
    };
    paths.sort();
    paths.dedup();
    Ok(paths)
}

/// The contents of `path` in `source`.
pub fn read(repo: &Repository, source: &TreeSource, path: &str) -> Result<FileContent> {
    let bytes = match source {
        TreeSource::Commit(oid) => {
            let id = commit_tree(repo, oid)?.get_path(Path::new(path))?.id();
            // The header alone: a huge blob isn't loaded just to be refused.
            let (size, _) = repo.odb()?.read_header(id)?;
            if size as u64 > MAX_EDIT_BYTES {
                return Ok(FileContent::TooLarge(size as u64));
            }
            repo.find_blob(id)?.content().to_vec()
        }
        TreeSource::WorkingTree => {
            let (full, size) = worktree::regular_file(&workdir(repo)?, path)?;
            if size > MAX_EDIT_BYTES {
                return Ok(FileContent::TooLarge(size));
            }
            std::fs::read(full)?
        }
    };
    if bytes.contains(&0) {
        return Ok(FileContent::Binary);
    }
    Ok(String::from_utf8(bytes).map_or(FileContent::Binary, FileContent::Text))
}

fn commit_tree<'r>(repo: &'r Repository, oid: &str) -> Result<Tree<'r>> {
    Ok(repo.find_commit(Oid::from_str(oid)?)?.tree()?)
}

fn tree_paths(tree: &Tree<'_>) -> Result<Vec<String>> {
    let mut paths = Vec::new();
    tree.walk(TreeWalkMode::PreOrder, |dir, entry| {
        if entry.kind() == Some(ObjectType::Blob)
            && let Ok(name) = entry.name()
        {
            paths.push(format!("{dir}{name}"));
        }
        TreeWalkResult::Ok
    })?;
    Ok(paths)
}

/// Tracked files not deleted on disk, plus untracked files (the status leaves out ignored ones).
fn working_paths(repo: &Repository, status: &WorkingStatus) -> Result<Vec<String>> {
    let with = |change| status.unstaged.iter().filter(move |e| e.change == change).map(|e| e.path.as_str());
    let deleted: HashSet<&str> = with(ChangeKind::Deleted).collect();
    let mut paths: Vec<String> = repo
        .index()?
        .iter()
        .filter(|e| e.mode != GITLINK_MODE)
        .map(|e| String::from_utf8_lossy(&e.path).into_owned())
        .filter(|p| !deleted.contains(p.as_str()))
        .collect();
    paths.extend(with(ChangeKind::Untracked).map(str::to_string));
    Ok(paths)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::status::working_status;
    use crate::git::testutil::TestRepo;

    fn list_of(t: &TestRepo, source: &TreeSource) -> Vec<String> {
        list(&t.repo, source, &working_status(&t.repo).unwrap()).unwrap()
    }

    #[test]
    fn lists_and_reads_a_commit() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "one\n", "a");
        let c = t.commit_file("src/b.rs", "fn b() {}\n", "b");
        t.commit_file("a.txt", "two\n", "a again");

        let src = &TreeSource::Commit(c.to_string());
        assert_eq!(list_of(&t, src), ["a.txt", "src/b.rs"]);
        assert_eq!(read(&t.repo, src, "a.txt").unwrap(), FileContent::Text("one\n".into()));
        assert!(read(&t.repo, src, "missing").is_err());
    }

    #[test]
    fn working_tree_skips_ignored_and_deleted() {
        let t = TestRepo::new();
        t.commit_file(".gitignore", "target/\n", "ignore");
        t.commit_file("gone.txt", "x", "gone");
        std::fs::remove_file(t.path().join("gone.txt")).unwrap();
        std::fs::create_dir_all(t.path().join("target")).unwrap();
        std::fs::write(t.path().join("target/out"), "built").unwrap();
        std::fs::create_dir_all(t.path().join("new")).unwrap();
        std::fs::write(t.path().join("new/file.txt"), "fresh").unwrap();

        let src = &TreeSource::WorkingTree;
        assert_eq!(list_of(&t, src), [".gitignore", "new/file.txt"]);
        assert_eq!(read(&t.repo, src, "new/file.txt").unwrap(), FileContent::Text("fresh".into()));
        assert!(read(&t.repo, src, "../outside").is_err());
        assert!(read(&t.repo, src, "new").is_err());
    }

    #[test]
    fn flags_binary_and_large_files() {
        let t = TestRepo::new();
        std::fs::write(t.path().join("bin"), [0u8, 1, 2]).unwrap();
        std::fs::write(t.path().join("latin1"), [0xE9u8]).unwrap();
        std::fs::write(t.path().join("big"), vec![b'a'; MAX_EDIT_BYTES as usize + 1]).unwrap();

        let src = &TreeSource::WorkingTree;
        assert_eq!(read(&t.repo, src, "bin").unwrap(), FileContent::Binary);
        assert_eq!(read(&t.repo, src, "latin1").unwrap(), FileContent::Binary);
        assert_eq!(read(&t.repo, src, "big").unwrap(), FileContent::TooLarge(MAX_EDIT_BYTES + 1));
    }

    #[test]
    fn a_large_blob_is_refused_from_its_header() {
        let t = TestRepo::new();
        let c = t.commit_file("big", &"a".repeat(MAX_EDIT_BYTES as usize + 1), "big");
        let src = &TreeSource::Commit(c.to_string());
        assert_eq!(read(&t.repo, src, "big").unwrap(), FileContent::TooLarge(MAX_EDIT_BYTES + 1));
    }
}
