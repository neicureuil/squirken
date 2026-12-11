//! UI-agnostic git layer built on `git2` (libgit2).
//!
//! Every public function takes plain paths / ids and returns owned, `Clone`-able
//! data structures so the layer can be unit-tested without a UI and shipped
//! across threads inside the controller's messages. `git2` is blocking, so
//! callers drive these on a background thread (`crate::runtime`, `crate::transfer`).

pub mod branch;
pub mod changes;
pub mod commit;
pub mod diff;
pub mod graph;
pub mod merge;
pub mod remote;
pub mod repo;
pub mod pick;
pub mod rebase;
pub mod stash;
pub mod status;
pub mod summary;
pub mod tag;
pub mod tree;
pub mod workfile;
pub mod worktrees;

#[cfg(any(test, feature = "testutil"))]
pub mod testutil;

use std::fmt;

/// Error type that is `Clone` (unlike `git2::Error`) so it can travel inside a
/// controller message. We collapse the underlying error to its message + class.
#[derive(Debug, Clone, thiserror::Error)]
pub enum GitError {
    #[error("git error: {0}")]
    Git(String),
    #[error("io error: {0}")]
    Io(String),
    #[error("{0}")]
    Message(String),
}

impl From<git2::Error> for GitError {
    fn from(e: git2::Error) -> Self {
        GitError::Git(e.message().to_string())
    }
}

impl From<std::io::Error> for GitError {
    fn from(e: std::io::Error) -> Self {
        GitError::Io(e.to_string())
    }
}

pub type Result<T> = std::result::Result<T, GitError>;

/// What a decoration on a commit points at. Drives ref-pill colors in the UI.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RefKind {
    Head,
    LocalBranch,
    RemoteBranch,
    Tag,
}

/// A ref decoration attached to a commit (e.g. `main`, `origin/main`, `v0.3.2`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RefLabel {
    pub name: String,
    pub kind: RefKind,
    /// For a local branch / HEAD: a remote branch of the same name sits on this
    /// same commit, so the two pills are merged into one (shown with a cloud).
    pub synced: bool,
}

/// The nature of a change to a single path.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ChangeKind {
    Added,
    Modified,
    Deleted,
    Renamed,
    Typechange,
    Conflicted,
    Untracked,
}

impl ChangeKind {
    /// Single-letter badge used in the file lists, GitKraken-style.
    pub fn badge(self) -> &'static str {
        match self {
            ChangeKind::Added => "A",
            ChangeKind::Modified => "M",
            ChangeKind::Deleted => "D",
            ChangeKind::Renamed => "R",
            ChangeKind::Typechange => "T",
            ChangeKind::Conflicted => "C",
            ChangeKind::Untracked => "U",
        }
    }
}

impl fmt::Display for ChangeKind {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.badge())
    }
}

/// The one spelling of a repository path the app stores and compares: absolute,
/// symlinks resolved, no trailing separator. On Windows that is `C:\dir`, never
/// the `\\?\C:\dir` `std::fs::canonicalize` returns (libgit2 can't open it and it
/// never matches the `C:/dir/` libgit2 reports). Falls back to `path` itself.
pub fn canonical(path: &std::path::Path) -> std::path::PathBuf {
    dunce::canonicalize(path).unwrap_or_else(|_| dunce::simplified(path).to_path_buf())
}

/// Abbreviate a full hex oid to the conventional 7-char short form.
pub fn short_oid(oid: &git2::Oid) -> String {
    let s = oid.to_string();
    s.chars().take(7).collect()
}

/// `short_oid` for a hex string (shorter input is returned whole).
pub fn short_hex(oid: &str) -> &str {
    &oid[..oid.len().min(7)]
}
