//! Test-only helpers for building throwaway repositories.

use std::cell::Cell;
use std::path::{Path, PathBuf};

use git2::{Repository, Signature, Time};
use tempfile::TempDir;

/// A temporary on-disk repository that cleans itself up when dropped.
pub struct TestRepo {
    dir: TempDir,
    pub repo: Repository,
    /// The next commit's time: commits are a second apart, oldest first,
    /// like a real history (several in the same second would make date
    /// order arbitrary).
    clock: Cell<i64>,
}

impl Default for TestRepo {
    fn default() -> Self {
        Self::new()
    }
}

impl TestRepo {
    pub fn new() -> Self {
        let dir = tempfile::tempdir().expect("tempdir");
        let repo = Repository::init(dir.path()).expect("init repo");
        {
            // Deterministic identity so tests don't depend on global config.
            let mut cfg = repo.config().unwrap();
            cfg.set_str("user.name", "Test User").unwrap();
            cfg.set_str("user.email", "test@example.com").unwrap();
        }
        Self { dir, repo, clock: Cell::new(1_700_000_000) }
    }

    pub fn path(&self) -> &Path {
        self.dir.path()
    }

    pub fn workdir(&self) -> PathBuf {
        self.dir.path().to_path_buf()
    }

    fn signature(&self) -> Signature<'static> {
        let time = self.clock.get();
        self.clock.set(time + 1);
        Signature::new("Test User", "test@example.com", &Time::new(time, 0)).unwrap()
    }

    /// Write `contents` to `rel_path`, stage it, and commit it onto HEAD.
    /// Returns the new commit's oid.
    pub fn commit_file(&self, rel_path: &str, contents: &str, message: &str) -> git2::Oid {
        let full = self.dir.path().join(rel_path);
        if let Some(parent) = full.parent() {
            std::fs::create_dir_all(parent).unwrap();
        }
        std::fs::write(&full, contents).unwrap();
        self.commit_paths(&[rel_path], message)
    }

    /// Commit a submodule at `rel`: a nested repository with one commit, recorded in `.gitmodules`.
    pub fn commit_submodule(&self, rel: &str) {
        let full = self.dir.path().join(rel);
        let inner = Repository::init(&full).unwrap();
        std::fs::write(full.join("f.txt"), "inner").unwrap();
        let mut index = inner.index().unwrap();
        index.add_path(Path::new("f.txt")).unwrap();
        index.write().unwrap();
        let tree = inner.find_tree(index.write_tree().unwrap()).unwrap();
        let sig = self.signature();
        inner.commit(Some("HEAD"), &sig, &sig, "inner", &tree, &[]).unwrap();
        let modules = format!("[submodule \"{rel}\"]\n\tpath = {rel}\n\turl = ./{rel}\n");
        std::fs::write(self.dir.path().join(".gitmodules"), modules).unwrap();
        self.commit_paths(&[".gitmodules", rel], "add submodule");
    }

    /// Stage `paths` as on disk and commit them onto HEAD.
    fn commit_paths(&self, paths: &[&str], message: &str) -> git2::Oid {
        let mut index = self.repo.index().unwrap();
        for path in paths {
            index.add_path(Path::new(path)).unwrap();
        }
        index.write().unwrap();
        let tree_oid = index.write_tree().unwrap();
        let tree = self.repo.find_tree(tree_oid).unwrap();

        let sig = self.signature();
        let parents = match self.repo.head() {
            Ok(head) => {
                let commit = head.peel_to_commit().unwrap();
                vec![commit]
            }
            Err(_) => vec![],
        };
        let parent_refs: Vec<&git2::Commit> = parents.iter().collect();
        self.repo
            .commit(Some("HEAD"), &sig, &sig, message, &tree, &parent_refs)
            .unwrap()
    }

    /// Create a branch at HEAD without switching to it.
    pub fn branch(&self, name: &str) {
        let head = self.repo.head().unwrap().peel_to_commit().unwrap();
        self.repo.branch(name, &head, false).unwrap();
    }

    /// Switch to the local branch `name`, overwriting the working tree.
    pub fn checkout(&self, name: &str) {
        self.repo.set_head(&format!("refs/heads/{name}")).unwrap();
        self.repo
            .checkout_head(Some(git2::build::CheckoutBuilder::new().force()))
            .unwrap();
    }
}
