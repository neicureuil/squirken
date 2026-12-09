//! Opening repositories and reading/writing the commit identity.

use std::path::{Path, PathBuf};

use git2::Repository;

use super::{GitError, Result};

/// Lightweight summary of an open repository, safe to hold in UI state.
#[derive(Debug, Clone)]
pub struct RepoInfo {
    /// The working directory (or the repo path for bare repos).
    pub path: PathBuf,
    /// Last path component, used as the workspace title.
    pub name: String,
    /// Short name of the currently checked-out branch, or `None` if detached.
    pub head_branch: Option<String>,
    /// True when HEAD is detached (not on a branch).
    pub detached: bool,
    /// The commit HEAD points at (`None` on an unborn branch).
    pub head_oid: Option<String>,
    /// The remote HEAD's branch pushes to (else `origin`, else the first one): its name and URL.
    pub remote: Option<(String, String)>,
}

/// The author/committer identity read from git config.
#[derive(Debug, Clone, Default, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub struct Identity {
    pub name: String,
    pub email: String,
}

impl Identity {
    pub fn is_complete(&self) -> bool {
        !self.name.trim().is_empty() && !self.email.trim().is_empty()
    }
}

/// Lower libgit2's process-wide memory ceilings (defaults on 64-bit: a 256 MiB
/// object cache and 8 GiB of mapped pack windows). Every operation reopens
/// its repository, so a big cache buys little and only inflates the peak of a
/// graph walk. Front ends call it once at startup, before any git work:
/// libgit2 doesn't synchronize these settings with running operations.
/// Later calls do nothing.
pub fn init_limits() {
    static ONCE: std::sync::Once = std::sync::Once::new();
    // SAFETY: called before any other thread touches libgit2 (see above).
    ONCE.call_once(|| unsafe {
        let _ = git2::opts::set_cache_max_size(32 << 20);
        let _ = git2::opts::set_mwindow_mapped_limit(256 << 20);
    });
}

/// Open the repository at (or above) `path`. Uses `discover` semantics so the
/// user can pick any directory inside a working tree.
pub fn open(path: &Path) -> Result<Repository> {
    Repository::discover(path).map_err(Into::into)
}

/// Read a compact, owned summary of the repository for the UI.
pub fn info(repo: &Repository) -> Result<RepoInfo> {
    let path = super::canonical(repo.workdir().unwrap_or_else(|| repo.path()));
    let name = path
        .file_name()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_else(|| "repository".to_string());

    let (head_branch, detached, head_oid) = match repo.head() {
        Ok(head) => {
            let oid = head.target().map(|oid| oid.to_string());
            if repo.head_detached().unwrap_or(false) {
                (None, true, oid)
            } else {
                (head.shorthand().ok().map(str::to_string), false, oid)
            }
        }
        // Unborn branch (fresh repo, no commits yet).
        Err(_) => (None, false, None),
    };

    Ok(RepoInfo {
        path,
        name,
        head_branch,
        detached,
        head_oid,
        remote: main_remote(repo),
    })
}

/// The remote HEAD's branch pushes to, else `origin`, else the first one: its name and URL.
fn main_remote(repo: &Repository) -> Option<(String, String)> {
    let url_of = |name: &str| repo.find_remote(name).ok()?.url().ok().map(|u| (name.to_string(), u.to_string()));
    let preferred = super::remote::resolve_remote_name(repo, None, None);
    url_of(&preferred).or_else(|| {
        let names = repo.remotes().ok()?;
        names.iter().flatten().flatten().find_map(url_of)
    })
}

/// `identity` as a signature, falling back to git config when it is incomplete.
pub fn signature(repo: &Repository, identity: &Identity) -> Result<git2::Signature<'static>> {
    Ok(if identity.is_complete() {
        git2::Signature::now(identity.name.trim(), identity.email.trim())?
    } else {
        repo.signature()?
    })
}

/// Refuse to start an operation while a merge, rebase, … is in progress.
pub fn ensure_idle(repo: &Repository) -> Result<()> {
    if repo.state() != git2::RepositoryState::Clean {
        return Err(GitError::Message("another operation (merge, rebase, …) is in progress".into()));
    }
    Ok(())
}

/// Whether tracked files have changes (untracked files and submodules don't count — a safe checkout guards them).
pub fn has_tracked_changes(repo: &Repository) -> Result<bool> {
    let mut opts = git2::StatusOptions::new();
    opts.include_untracked(false).include_ignored(false).exclude_submodules(true);
    Ok(!repo.statuses(Some(&mut opts))?.is_empty())
}

/// Refuse tracked changes before `doing` something.
pub fn ensure_clean(repo: &Repository, doing: &str) -> Result<()> {
    if has_tracked_changes(repo)? {
        return Err(GitError::Message(format!("commit or stash your changes before {doing}")));
    }
    Ok(())
}

/// Delete a file or directory, already gone being fine.
pub fn remove_if_present(path: &Path) -> Result<()> {
    let removed = if path.is_dir() { std::fs::remove_dir_all(path) } else { std::fs::remove_file(path) };
    match removed {
        Err(e) if e.kind() != std::io::ErrorKind::NotFound => Err(e.into()),
        _ => Ok(()),
    }
}

pub fn workdir(repo: &Repository) -> Result<PathBuf> {
    repo.workdir()
        .map(Path::to_path_buf)
        .ok_or_else(|| GitError::Message("bare repositories have no working tree".into()))
}

/// Check out `oid` safely, then point HEAD (or its branch) at it; a refused checkout moves nothing.
pub fn advance_head(repo: &Repository, oid: git2::Oid, reflog: &str) -> Result<()> {
    let commit = repo.find_commit(oid)?;
    let mut checkout = git2::build::CheckoutBuilder::new();
    checkout.safe();
    repo.checkout_tree(commit.as_object(), Some(&mut checkout)).map_err(|e| {
        GitError::Message(format!(
            "your local changes would be overwritten — commit or stash them first ({})",
            e.message()
        ))
    })?;
    repo.head()?.set_target(oid, reflog)?;
    Ok(())
}

/// Read the effective `user.name` / `user.email` (repo config, then global).
pub fn read_identity(repo: &Repository) -> Result<Identity> {
    let cfg = repo.config()?;
    let name = cfg.get_string("user.name").unwrap_or_default();
    let email = cfg.get_string("user.email").unwrap_or_default();
    Ok(Identity { name, email })
}

/// Write `user.name` / `user.email` into the repository-local config.
pub fn write_identity(repo: &Repository, identity: &Identity) -> Result<()> {
    if !identity.is_complete() {
        return Err(GitError::Message(
            "name and email are both required".into(),
        ));
    }
    let mut cfg = repo.config()?;
    cfg.set_str("user.name", identity.name.trim())?;
    cfg.set_str("user.email", identity.email.trim())?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    #[test]
    fn open_and_info_reports_branch() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "hello", "first");
        let repo = open(t.path()).unwrap();
        let info = info(&repo).unwrap();
        assert!(!info.detached);
        // Default branch name depends on libgit2 config; just assert one exists.
        assert!(info.head_branch.is_some());
        // libgit2's `C:/dir/` or `/private/var/…/` comes back in the app's one spelling.
        assert_eq!(info.path, crate::git::canonical(t.path()));
        assert!(!info.path.to_string_lossy().starts_with(r"\\?\"));
    }

    #[test]
    fn identity_roundtrip() {
        let t = TestRepo::new();
        let repo = open(t.path()).unwrap();
        let id = Identity {
            name: "Dana Lee".into(),
            email: "dana@example.com".into(),
        };
        write_identity(&repo, &id).unwrap();
        assert_eq!(read_identity(&repo).unwrap(), id);
    }
}
