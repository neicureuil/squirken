//! Remote transport: fetch / pull / push. These run on a background thread and
//! report progress through an injected `Fn(RemoteProgress)` so the module stays
//! independent of tokio (see `crate::transfer` for the bridge).

use std::cell::{Cell, RefCell};
use std::path::{Path, PathBuf};
use std::sync::Arc;

use auth_git2::{GitAuthenticator, Prompter};
use git2::build::RepoBuilder;
use git2::{
    AutotagOption, FetchOptions, FetchPrune, PushOptions, RemoteCallbacks, Repository,
};

use super::{GitError, Result};

/// Progress sink: `crate::transfer` forwards ticks into the async stream.
/// A trait object keeps these functions monomorphization-free.
pub type ProgressSink<'a> = &'a dyn Fn(RemoteProgress);

thread_local! {
    /// Set by `cancellable` for the transport running on this thread.
    static CANCELLED: RefCell<Option<Box<dyn Fn() -> bool>>> = const { RefCell::new(None) };
}

/// Run `f` (a transport on this thread) so that it aborts at its next progress
/// callback once `cancelled` returns true. Keeps the transport signatures unchanged.
pub fn cancellable<R>(cancelled: impl Fn() -> bool + 'static, f: impl FnOnce() -> R) -> R {
    struct Reset;
    impl Drop for Reset {
        fn drop(&mut self) {
            CANCELLED.with(|c| c.borrow_mut().take());
        }
    }
    CANCELLED.with(|c| *c.borrow_mut() = Some(Box::new(cancelled)));
    let _reset = Reset;
    f()
}

fn cancelled() -> bool {
    CANCELLED.with(|c| c.borrow().as_ref().is_some_and(|f| f()))
}

/// Progress ticks emitted during a transfer. Kept cheap to clone — every tick
/// becomes a `TransferEvent`.
#[derive(Debug, Clone)]
pub enum RemoteProgress {
    /// Free-form sideband text from the server (`remote: ...`).
    Sideband(String),
    /// Objects/bytes received during fetch/clone.
    Transfer {
        received_objects: usize,
        total_objects: usize,
        indexed_objects: usize,
        received_bytes: usize,
    },
    /// Objects pushed during push.
    Push { current: usize, total: usize, bytes: usize },
}

/// Outcome of a fetch — what `pull` then acts on.
#[derive(Debug, Clone)]
pub struct FetchOutcome {
    pub remote: String,
    pub received_objects: usize,
}

/// Outcome of a pull.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum PullOutcome {
    UpToDate,
    FastForwarded { to: String },
    /// Diverged: the caller merges the fetched `upstream` (e.g. `origin/main`).
    MergeRequired { upstream: String },
}

/// Outcome of a push.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PushOutcome {
    Pushed,
    /// Rejected as non-fast-forward: the remote branch has commits the local
    /// one lacks (rewritten history). Only a force push would go through.
    NeedsForce,
}

/// Something the user must supply for a transport to authenticate. Asked only
/// after ssh-agent, key files and the git credential helper came up empty.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CredentialRequest {
    /// HTTPS username + password (or token). `username` is set when the
    /// remote URL already carries one.
    UserPass { url: String, username: Option<String> },
    /// Passphrase of an encrypted SSH private key.
    SshPassphrase { key: PathBuf },
}

impl CredentialRequest {
    /// Stable id for remembering the answer: the remote's host, or the key path.
    pub fn key(&self) -> String {
        match self {
            CredentialRequest::UserPass { url, .. } => host_of(url).to_string(),
            CredentialRequest::SshPassphrase { key } => key.display().to_string(),
        }
    }
}

/// The user's answer to a `CredentialRequest`.
#[derive(Clone, PartialEq, Eq)]
pub enum Credential {
    UserPass { username: String, password: String },
    Passphrase(String),
}

impl std::fmt::Debug for Credential {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Credential::UserPass { username, .. } => {
                write!(f, "UserPass {{ username: {username:?}, password: <redacted> }}")
            }
            Credential::Passphrase(_) => f.write_str("Passphrase(<redacted>)"),
        }
    }
}

/// Answers credential requests. Called on the transport thread and may block
/// until the user responds; `None` means cancelled / nothing to offer.
pub type CredentialPrompt = Arc<dyn Fn(CredentialRequest) -> Option<Credential> + Send + Sync>;

/// A prompt that never answers: the transport only uses non-interactive
/// sources (ssh-agent, unencrypted keys, credential helper).
#[cfg(test)]
pub fn no_prompt() -> CredentialPrompt {
    Arc::new(|_| None)
}

/// Host part of a remote URL (`https://user@host/path`, `user@host:path`).
pub(crate) fn host_of(url: &str) -> &str {
    let authority = match url.split_once("://") {
        Some((_, rest)) => rest.split('/').next().unwrap_or(rest),
        None => url.split(':').next().unwrap_or(url),
    };
    authority.rsplit('@').next().unwrap_or(authority)
}

/// Routes auth-git2's prompts to a `CredentialPrompt` instead of the terminal
/// (its default prompter reads from the controlling tty).
#[derive(Clone)]
struct UiPrompter(CredentialPrompt);

impl Prompter for UiPrompter {
    fn prompt_username_password(&mut self, url: &str, _: &git2::Config) -> Option<(String, String)> {
        let request = CredentialRequest::UserPass { url: url.to_string(), username: None };
        match (self.0)(request)? {
            Credential::UserPass { username, password } => Some((username, password)),
            Credential::Passphrase(_) => None,
        }
    }

    fn prompt_password(&mut self, username: &str, url: &str, _: &git2::Config) -> Option<String> {
        let request = CredentialRequest::UserPass {
            url: url.to_string(),
            username: Some(username.to_string()),
        };
        match (self.0)(request)? {
            Credential::UserPass { password, .. } => Some(password),
            Credential::Passphrase(_) => None,
        }
    }

    fn prompt_ssh_key_passphrase(&mut self, key: &Path, _: &git2::Config) -> Option<String> {
        let request = CredentialRequest::SshPassphrase { key: key.to_path_buf() };
        match (self.0)(request)? {
            Credential::Passphrase(passphrase) => Some(passphrase),
            Credential::UserPass { .. } => None,
        }
    }
}

/// The config auth-git2 reads `credential.helper` from. Apple's git declares
/// `credential.helper = osxkeychain` in its own system gitconfig (inside Xcode /
/// the Command Line Tools), which libgit2 never reads — so the terminal finds
/// keychain logins and Squirken would prompt. When no helper is configured on
/// macOS, layer one in pointing at the `git-credential-osxkeychain` binary.
/// Best-effort: any failure leaves `config` as it was.
fn credential_config(mut config: git2::Config) -> git2::Config {
    #[cfg(target_os = "macos")]
    if config.get_string("credential.helper").is_err()
        && let Some((file, contents)) = osxkeychain_config()
    {
        // Rewritten (atomically) only when missing, e.g. after a temp-dir cleanup.
        let added = config.add_file(file, git2::ConfigLevel::App, true).is_ok()
            || (crate::settings::write_atomic(file, contents.as_bytes()).is_ok()
                && config.add_file(file, git2::ConfigLevel::App, true).is_ok());
        let _ = added;
    }
    config
}

/// A one-line gitconfig enabling the osxkeychain helper (libgit2 can only layer
/// config from files): its path and contents, located once per process.
#[cfg(target_os = "macos")]
fn osxkeychain_config() -> Option<&'static (PathBuf, String)> {
    static CONFIG: std::sync::OnceLock<Option<(PathBuf, String)>> = std::sync::OnceLock::new();
    CONFIG
        .get_or_init(|| {
            let helper = osxkeychain_helper()?;
            let helper = helper.to_str()?;
            // The path goes inside a quoted gitconfig value and a single-quoted shell word.
            if helper.contains(['\'', '"', '\\']) {
                return None;
            }
            let file = std::env::temp_dir().join("squirken-credential-helper.gitconfig");
            // `!` makes git2 run the command through `sh` as-is (`'<path>' get`).
            let contents = format!("[credential]\n\thelper = \"!'{helper}'\"\n");
            let current = std::fs::read_to_string(&file).ok();
            if current.as_deref() != Some(contents.as_str()) {
                crate::settings::write_atomic(&file, contents.as_bytes()).ok()?;
            }
            Some((file, contents))
        })
        .as_ref()
}

/// The `git-credential-osxkeychain` binary shipped with the active developer
/// dir (what `xcode-select` points at), the Command Line Tools, or Homebrew's
/// git. Located directly so we never run the `/usr/bin/git` shim, which pops
/// an "install developer tools" dialog on machines without them.
#[cfg(target_os = "macos")]
fn osxkeychain_helper() -> Option<PathBuf> {
    let developer_dirs = [
        std::fs::read_link("/var/db/xcode_select_link").ok(),
        Some(PathBuf::from("/Library/Developer/CommandLineTools")),
    ];
    let git_core_dirs = developer_dirs
        .into_iter()
        .flatten()
        .map(|dir| dir.join("usr/libexec/git-core"))
        .chain([
            PathBuf::from("/opt/homebrew/opt/git/libexec/git-core"),
            PathBuf::from("/usr/local/opt/git/libexec/git-core"),
        ]);
    git_core_dirs
        .map(|dir| dir.join("git-credential-osxkeychain"))
        .find(|helper| helper.is_file())
}

fn authenticator(prompt: &CredentialPrompt) -> GitAuthenticator {
    GitAuthenticator::default().set_prompter(UiPrompter(prompt.clone()))
}

fn callbacks<'a>(
    authenticator: &'a GitAuthenticator,
    config: &'a git2::Config,
    on_progress: ProgressSink<'a>,
) -> RemoteCallbacks<'a> {
    let mut cb = RemoteCallbacks::new();
    credentials(&mut cb, authenticator, config);

    cb.transfer_progress(move |stats| {
        on_progress(RemoteProgress::Transfer {
            received_objects: stats.received_objects(),
            total_objects: stats.total_objects(),
            indexed_objects: stats.indexed_objects(),
            received_bytes: stats.received_bytes(),
        });
        !cancelled()
    });
    sideband(&mut cb, on_progress);
    cb
}

fn credentials<'a>(cb: &mut RemoteCallbacks<'a>, auth: &'a GitAuthenticator, config: &'a git2::Config) {
    let mut inner = auth.credentials(config);
    cb.credentials(move |url, user, allowed| {
        if cancelled() {
            return Err(git2::Error::from_str("cancelled"));
        }
        inner(url, user, allowed)
    });
}

/// Forward `remote: …` text; returning false here is also how a push gets cancelled.
fn sideband<'a>(cb: &mut RemoteCallbacks<'a>, on_progress: ProgressSink<'a>) {
    cb.sideband_progress(move |data| {
        let text = String::from_utf8_lossy(data).trim().to_string();
        if !text.is_empty() {
            on_progress(RemoteProgress::Sideband(text));
        }
        !cancelled()
    });
}

/// Remote to use: explicit, else `branch`'s (default: HEAD's) configured one, else `origin`.
pub(crate) fn resolve_remote_name(repo: &Repository, explicit: Option<&str>, branch: Option<&str>) -> String {
    if let Some(name) = explicit {
        return name.to_string();
    }
    let head = repo.head().ok();
    let branch = branch.or_else(|| head.as_ref().and_then(|h| h.shorthand().ok()));
    if let Some(branch) = branch
        && let Ok(cfg) = repo.config()
        && let Ok(remote) = cfg.get_string(&format!("branch.{branch}.remote")) {
            return remote;
        }
    "origin".to_string()
}

/// Fetch from a remote, updating remote-tracking refs; `prune` drops those whose
/// branch is gone from the remote (`git fetch --prune`).
pub fn fetch(
    repo_path: &Path,
    remote: Option<&str>,
    prune: bool,
    on_progress: ProgressSink,
    prompt: &CredentialPrompt,
) -> Result<FetchOutcome> {
    let repo = Repository::open(repo_path)?;
    let remote_name = resolve_remote_name(&repo, remote, None);
    let mut remote = repo.find_remote(&remote_name)?;

    let auth = authenticator(prompt);
    let config = credential_config(repo.config()?);
    let mut fo = FetchOptions::new();
    fo.remote_callbacks(callbacks(&auth, &config, on_progress));
    fo.download_tags(AutotagOption::All);
    fo.prune(if prune { FetchPrune::On } else { FetchPrune::Off });

    // Empty refspec slice => use the remote's configured fetch refspecs.
    let refspecs: [&str; 0] = [];
    remote.fetch(&refspecs, Some(&mut fo), None)?;

    let stats = remote.stats();
    Ok(FetchOutcome {
        remote: remote_name,
        received_objects: stats.received_objects(),
    })
}

/// Fetch, then fast-forward `branch` (default: HEAD's); a diverged HEAD returns `MergeRequired`, another branch fails.
pub fn pull(
    repo_path: &Path,
    remote: Option<&str>,
    branch: Option<&str>,
    prune: bool,
    on_progress: ProgressSink,
    prompt: &CredentialPrompt,
) -> Result<PullOutcome> {
    let repo = Repository::open(repo_path)?;
    let head = repo.head().ok();
    let head_branch = head.as_ref().filter(|h| h.is_branch()).and_then(|h| h.shorthand().ok());
    let branch_name = branch
        .or(head_branch)
        .ok_or_else(|| GitError::Message("HEAD is detached; cannot pull".into()))?
        .to_string();
    let remote = resolve_remote_name(&repo, remote, Some(&branch_name));
    fetch(repo_path, Some(&remote), prune, on_progress, prompt)?;

    let local = repo.find_branch(&branch_name, git2::BranchType::Local)?;
    let upstream = local
        .upstream()
        .map_err(|_| GitError::Message(format!("'{branch_name}' has no upstream")))?;
    let upstream_oid = upstream
        .get()
        .target()
        .ok_or_else(|| GitError::Message("upstream has no target".into()))?;

    let annotated = repo.find_annotated_commit(upstream_oid)?;
    let (analysis, _) = repo.merge_analysis_for_ref(local.get(), &[&annotated])?;
    let is_head = head_branch == Some(branch_name.as_str());

    if analysis.is_up_to_date() {
        Ok(PullOutcome::UpToDate)
    } else if analysis.is_fast_forward() {
        if is_head {
            // A safe checkout keeps (or refuses over) local changes.
            super::repo::advance_head(&repo, upstream_oid, "pull: fast-forward")?;
        } else {
            local.into_reference().set_target(upstream_oid, "pull: fast-forward")?;
        }
        Ok(PullOutcome::FastForwarded {
            to: super::short_oid(&upstream_oid),
        })
    } else if is_head {
        let upstream = upstream.name().ok().flatten().unwrap_or_default().to_string();
        Ok(PullOutcome::MergeRequired { upstream })
    } else {
        Err(GitError::Message(format!("'{branch_name}' has diverged from its upstream — check it out to merge")))
    }
}

/// Push `branch` (default: the current one) to `remote`: to its upstream
/// branch when it tracks one there, else to the same name, which then becomes
/// its upstream.
///
/// A non-fast-forward rejection comes back as `PushOutcome::NeedsForce`, so
/// the caller can ask before retrying with `force`. A force push overwrites
/// only what was last fetched (`--force-with-lease`, which libgit2 lacks): if
/// the remote tip moved since, it fails instead.
pub fn push(
    repo_path: &Path,
    remote: Option<&str>,
    branch: Option<&str>,
    force: bool,
    on_progress: ProgressSink,
    prompt: &CredentialPrompt,
) -> Result<PushOutcome> {
    let repo = Repository::open(repo_path)?;
    let remote_name = resolve_remote_name(&repo, remote, branch);
    let mut remote_handle = repo.find_remote(&remote_name)?;

    let detached = || GitError::Message("HEAD is detached; specify a branch".into());
    let local_name = match branch {
        Some(b) => b.to_string(),
        None => {
            let head = repo.head()?;
            if !head.is_branch() {
                return Err(detached());
            }
            head.shorthand().map_err(|_| detached())?.to_string()
        }
    };
    let cfg = repo.config()?;
    let tracked = cfg
        .get_string(&format!("branch.{local_name}.merge"))
        .ok()
        .filter(|_| cfg.get_string(&format!("branch.{local_name}.remote")).ok().as_deref() == Some(remote_name.as_str()));
    let set_upstream = tracked.is_none();
    let dst = tracked.unwrap_or_else(|| format!("refs/heads/{local_name}"));
    let branch_name = dst.strip_prefix("refs/heads/").unwrap_or(&dst).to_string();
    let refspec = format!("{}refs/heads/{local_name}:{dst}", if force { "+" } else { "" });
    // The lease: the remote tip we expect to overwrite (`None` = absent).
    let lease = force.then(|| {
        repo.find_reference(&format!("refs/remotes/{remote_name}/{branch_name}"))
            .ok()
            .and_then(|r| r.target())
    });

    let auth = authenticator(prompt);
    let config = credential_config(repo.config()?);
    // The server's verdict on our ref (`None` = accepted).
    let rejection = RefCell::new(None::<String>);
    let lease_broken = Cell::new(false);

    let mut cb = RemoteCallbacks::new();
    credentials(&mut cb, &auth, &config);
    cb.push_transfer_progress(move |current, total, bytes| {
        on_progress(RemoteProgress::Push { current, total, bytes });
    });
    sideband(&mut cb, on_progress);
    cb.push_update_reference(|_refname, status| {
        if let Some(status) = status {
            *rejection.borrow_mut() = Some(status.to_string());
        }
        Ok(())
    });
    if let Some(expected) = lease {
        let (dst, lease_broken) = (&dst, &lease_broken);
        cb.push_negotiation(move |updates| {
            if cancelled() {
                return Err(git2::Error::from_str("cancelled"));
            }
            let moved = updates.iter().any(|u| {
                let current = Some(u.src()).filter(|oid| !oid.is_zero());
                u.dst_refname().ok() == Some(dst.as_str()) && current != expected
            });
            if moved {
                lease_broken.set(true);
                return Err(git2::Error::from_str("remote branch moved since the last fetch"));
            }
            Ok(())
        });
    }

    let mut po = PushOptions::new();
    po.remote_callbacks(cb);
    let pushed = remote_handle.push(&[refspec.as_str()], Some(&mut po));
    drop(po);
    match pushed {
        Err(_) if lease_broken.get() => Err(GitError::Message(format!(
            "{remote_name}/{branch_name} changed since the last fetch — fetch, then try again"
        ))),
        Err(e) if e.code() == git2::ErrorCode::NotFastForward => Ok(PushOutcome::NeedsForce),
        Err(e) => Err(e.into()),
        Ok(()) => match rejection.into_inner() {
            None => {
                if set_upstream {
                    // The repo's own file: `config` may have the credential layer added on top.
                    let mut cfg = repo.config()?.open_level(git2::ConfigLevel::Local)?;
                    cfg.set_str(&format!("branch.{local_name}.remote"), &remote_name)?;
                    cfg.set_str(&format!("branch.{local_name}.merge"), &dst)?;
                }
                Ok(PushOutcome::Pushed)
            }
            Some(status) if is_non_fast_forward(&status) => Ok(PushOutcome::NeedsForce),
            Some(status) => Err(GitError::Message(format!("Push rejected: {status}"))),
        },
    }
}

/// Push the tag `tag` (its short name) to `remote` (default: the current
/// branch's remote, else `origin`). Never forced: a tag the remote already
/// holds at another commit is rejected.
pub fn push_tag(
    repo_path: &Path,
    remote: Option<&str>,
    tag: &str,
    on_progress: ProgressSink,
    prompt: &CredentialPrompt,
) -> Result<String> {
    let repo = Repository::open(repo_path)?;
    let remote_name = resolve_remote_name(&repo, remote, None);
    let mut remote_handle = repo.find_remote(&remote_name)?;
    let refname = format!("refs/tags/{tag}");
    repo.find_reference(&refname)
        .map_err(|_| GitError::Message(format!("No tag named {tag}")))?;
    let refspec = format!("{refname}:{refname}");

    let auth = authenticator(prompt);
    let config = credential_config(repo.config()?);
    let rejection = RefCell::new(None::<String>);

    let mut cb = RemoteCallbacks::new();
    credentials(&mut cb, &auth, &config);
    cb.push_transfer_progress(move |current, total, bytes| {
        on_progress(RemoteProgress::Push { current, total, bytes });
    });
    sideband(&mut cb, on_progress);
    cb.push_update_reference(|_refname, status| {
        if let Some(status) = status {
            *rejection.borrow_mut() = Some(status.to_string());
        }
        Ok(())
    });
    // A tag the remote holds elsewhere stays put (git refuses it too; libgit2
    // would let a fast-forward through).
    let exists = Cell::new(false);
    cb.push_negotiation(|updates| {
        if cancelled() {
            return Err(git2::Error::from_str("cancelled"));
        }
        if updates.iter().any(|u| !u.src().is_zero() && u.src() != u.dst()) {
            exists.set(true);
            return Err(git2::Error::from_str("tag already exists on the remote"));
        }
        Ok(())
    });

    let mut po = PushOptions::new();
    po.remote_callbacks(cb);
    let pushed = remote_handle.push(&[refspec.as_str()], Some(&mut po));
    drop(po);
    match pushed {
        Err(_) if exists.get() => {
            return Err(GitError::Message(format!("Tag {tag} already exists on {remote_name} at another commit")));
        }
        other => other?,
    }
    match rejection.into_inner() {
        None => Ok(remote_name),
        Some(status) => Err(GitError::Message(format!("Push rejected: {status}"))),
    }
}

/// Whether a server's ref-update status means only a force push would land.
fn is_non_fast_forward(status: &str) -> bool {
    let status = status.to_ascii_lowercase();
    ["non-fast-forward", "fetch first", "stale info"]
        .iter()
        .any(|needle| status.contains(needle))
}

/// Clone `url` into `dest`, streaming transfer progress.
pub fn clone(
    url: &str,
    dest: &Path,
    on_progress: ProgressSink,
    prompt: &CredentialPrompt,
) -> Result<PathBuf> {
    let auth = authenticator(prompt);
    let config = credential_config(git2::Config::open_default()?);

    let mut fo = FetchOptions::new();
    fo.remote_callbacks(callbacks(&auth, &config, on_progress));

    let mut builder = RepoBuilder::new();
    builder.fetch_options(fo);
    builder
        .clone(url, dest)
        .map(|_repo| dest.to_path_buf())
        .map_err(Into::into)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    #[test]
    fn resolve_defaults_to_origin() {
        let t = TestRepo::new();
        t.commit_file("a", "1", "c1");
        assert_eq!(resolve_remote_name(&t.repo, None, None), "origin");
        assert_eq!(resolve_remote_name(&t.repo, Some("upstream"), None), "upstream");
    }

    #[test]
    fn fetch_unknown_remote_errors() {
        let t = TestRepo::new();
        t.commit_file("a", "1", "c1");
        let noop = |_p: RemoteProgress| {};
        assert!(fetch(t.path(), Some("nope"), true, &noop, &no_prompt()).is_err());
    }

    #[cfg(target_os = "macos")]
    #[test]
    fn credential_config_falls_back_to_osxkeychain() {
        let Some(helper) = osxkeychain_helper() else {
            return; // no developer tools on this machine
        };
        let config = credential_config(git2::Config::new().unwrap());
        let configured = config.get_string("credential.helper").unwrap();
        assert!(configured.contains(helper.to_str().unwrap()), "{configured}");
    }

    #[test]
    fn host_of_handles_url_shapes() {
        assert_eq!(host_of("https://github.com/a/b.git"), "github.com");
        assert_eq!(host_of("https://me@git.example.com:8443/a/b"), "git.example.com:8443");
        assert_eq!(host_of("git@github.com:a/b.git"), "github.com");
    }

    /// `t` with a bare `origin` in a tempdir; returns the bare repo, its dir,
    /// and the checked-out branch name.
    fn with_bare_origin(t: &TestRepo) -> (Repository, tempfile::TempDir, String) {
        let dir = tempfile::tempdir().unwrap();
        let bare = Repository::init_bare(dir.path()).unwrap();
        t.repo.remote("origin", dir.path().to_str().unwrap()).unwrap();
        let branch = t.repo.head().unwrap().shorthand().unwrap().to_string();
        (bare, dir, branch)
    }

    fn push_head(t: &TestRepo, force: bool) -> Result<PushOutcome> {
        let noop = |_p: RemoteProgress| {};
        push(t.path(), None, None, force, &noop, &no_prompt())
    }

    /// Move the branch back one commit and commit something else: diverged.
    fn rewrite_last_commit(t: &TestRepo) -> git2::Oid {
        let head = t.repo.head().unwrap().peel_to_commit().unwrap();
        let parent = head.parent(0).unwrap();
        t.repo.reset(parent.as_object(), git2::ResetType::Hard, None).unwrap();
        t.commit_file("b", "rewritten", "rewritten")
    }

    fn tip(bare: &Repository, branch: &str) -> git2::Oid {
        bare.refname_to_id(&format!("refs/heads/{branch}")).unwrap()
    }

    #[test]
    fn push_needs_force_after_rewrite_then_force_lands() {
        let t = TestRepo::new();
        t.commit_file("a", "1", "c1");
        let c2 = t.commit_file("b", "2", "c2");
        let (bare, _dir, branch) = with_bare_origin(&t);
        assert_eq!(push_head(&t, false).unwrap(), PushOutcome::Pushed);
        assert_eq!(tip(&bare, &branch), c2);

        let c3 = rewrite_last_commit(&t);
        assert_eq!(push_head(&t, false).unwrap(), PushOutcome::NeedsForce);
        assert_eq!(tip(&bare, &branch), c2, "a rejected push leaves the remote alone");

        assert_eq!(push_head(&t, true).unwrap(), PushOutcome::Pushed);
        assert_eq!(tip(&bare, &branch), c3);
    }

    #[test]
    fn fetch_prunes_branches_deleted_on_the_remote_only_when_asked() {
        let t = TestRepo::new();
        let c1 = t.commit_file("a", "1", "c1");
        let (bare, _dir, _) = with_bare_origin(&t);
        t.branch("gone");
        let noop = |_p: RemoteProgress| {};
        push(t.path(), None, Some("gone"), false, &noop, &no_prompt()).unwrap();
        fetch(t.path(), None, true, &noop, &no_prompt()).unwrap();
        assert!(t.repo.find_reference("refs/remotes/origin/gone").is_ok());

        bare.find_reference("refs/heads/gone").unwrap().delete().unwrap();
        t.repo.tag_lightweight("local-only", &t.repo.find_object(c1, None).unwrap(), false).unwrap();
        fetch(t.path(), None, false, &noop, &no_prompt()).unwrap();
        assert!(t.repo.find_reference("refs/remotes/origin/gone").is_ok(), "kept without prune");
        fetch(t.path(), None, true, &noop, &no_prompt()).unwrap();

        assert!(t.repo.find_reference("refs/remotes/origin/gone").is_err(), "stale ref pruned");
        assert!(t.repo.find_reference("refs/tags/local-only").is_ok(), "local tags survive");
    }

    fn pull_head(t: &TestRepo) -> Result<PullOutcome> {
        let noop = |_p: RemoteProgress| {};
        pull(t.path(), None, None, true, &noop, &no_prompt())
    }

    /// origin is one commit (touching `a.txt`) ahead of the local branch, which tracks it.
    fn behind_origin() -> (TestRepo, tempfile::TempDir, git2::Oid, git2::Oid) {
        let t = TestRepo::new();
        t.commit_file("b.txt", "b\n", "b");
        let c1 = t.commit_file("a.txt", "1\n", "c1");
        let (_bare, dir, _) = with_bare_origin(&t);
        let c2 = t.commit_file("a.txt", "2\n", "c2");
        assert_eq!(push_head(&t, false).unwrap(), PushOutcome::Pushed);
        {
            let c1_commit = t.repo.find_commit(c1).unwrap();
            t.repo.reset(c1_commit.as_object(), git2::ResetType::Hard, None).unwrap();
        }
        (t, dir, c1, c2)
    }

    #[test]
    fn fast_forward_pull_keeps_unrelated_local_edits() {
        let (t, _dir, _, c2) = behind_origin();
        std::fs::write(t.path().join("b.txt"), "local\n").unwrap();
        assert!(matches!(pull_head(&t).unwrap(), PullOutcome::FastForwarded { .. }));
        assert_eq!(t.repo.head().unwrap().target(), Some(c2));
        assert_eq!(std::fs::read_to_string(t.path().join("a.txt")).unwrap(), "2\n");
        assert_eq!(std::fs::read_to_string(t.path().join("b.txt")).unwrap(), "local\n");
    }

    #[test]
    fn fast_forward_pull_refuses_to_overwrite_local_edits() {
        let (t, _dir, c1, _) = behind_origin();
        std::fs::write(t.path().join("a.txt"), "local\n").unwrap();
        assert!(pull_head(&t).is_err());
        assert_eq!(t.repo.head().unwrap().target(), Some(c1), "the branch didn't move");
        assert_eq!(std::fs::read_to_string(t.path().join("a.txt")).unwrap(), "local\n");
    }

    #[test]
    fn push_tag_sends_the_tag_and_refuses_to_move_it() {
        let t = TestRepo::new();
        let c1 = t.commit_file("a", "1", "c1");
        let (bare, _dir, _) = with_bare_origin(&t);
        let noop = |_p: RemoteProgress| {};
        t.repo.tag_lightweight("v1", &t.repo.find_object(c1, None).unwrap(), false).unwrap();
        assert_eq!(push_tag(t.path(), None, "v1", &noop, &no_prompt()).unwrap(), "origin");
        assert_eq!(bare.refname_to_id("refs/tags/v1").unwrap(), c1);
        // Pushing it again is a no-op.
        push_tag(t.path(), None, "v1", &noop, &no_prompt()).unwrap();

        let c2 = t.commit_file("b", "2", "c2");
        t.repo.tag_lightweight("v1", &t.repo.find_object(c2, None).unwrap(), true).unwrap();
        assert!(push_tag(t.path(), None, "v1", &noop, &no_prompt()).is_err());
        assert_eq!(bare.refname_to_id("refs/tags/v1").unwrap(), c1, "the remote tag didn't move");

        assert!(push_tag(t.path(), None, "nope", &noop, &no_prompt()).is_err());
    }

    #[test]
    fn push_refuses_detached_head() {
        let t = TestRepo::new();
        let c1 = t.commit_file("a", "1", "c1");
        let (bare, _dir, _) = with_bare_origin(&t);
        t.repo.set_head_detached(c1).unwrap();
        let err = push_head(&t, false).unwrap_err().to_string();
        assert!(err.contains("detached"), "{err}");
        assert!(bare.find_reference("refs/heads/HEAD").is_err());
    }

    #[test]
    fn push_goes_to_the_configured_upstream_branch() {
        let t = TestRepo::new();
        let c1 = t.commit_file("a", "1", "c1");
        let (bare, _dir, branch) = with_bare_origin(&t);
        let mut cfg = t.repo.config().unwrap();
        cfg.set_str(&format!("branch.{branch}.remote"), "origin").unwrap();
        cfg.set_str(&format!("branch.{branch}.merge"), "refs/heads/elsewhere").unwrap();
        assert_eq!(push_head(&t, false).unwrap(), PushOutcome::Pushed);
        assert_eq!(tip(&bare, "elsewhere"), c1);
        assert!(bare.find_reference(&format!("refs/heads/{branch}")).is_err());
    }

    #[test]
    fn cancelled_transport_stops() {
        let (_t, dir, _, _) = behind_origin();
        let u = TestRepo::new();
        u.repo.remote("origin", dir.path().to_str().unwrap()).unwrap();
        let noop = |_p: RemoteProgress| {};
        let fetched = cancellable(|| true, || fetch(u.path(), None, true, &noop, &no_prompt()));
        assert!(fetched.is_err());
        assert!(!cancelled(), "the flag is scoped to the call");
    }

    #[test]
    fn force_push_refuses_when_remote_moved_since_fetch() {
        let t = TestRepo::new();
        t.commit_file("a", "1", "c1");
        let c2 = t.commit_file("b", "2", "c2");
        let (bare, _dir, branch) = with_bare_origin(&t);
        push_head(&t, false).unwrap();

        // Someone else pushes on top of c2; we haven't fetched it.
        let sig = git2::Signature::now("Other", "other@example.com").unwrap();
        let tree = bare.find_tree(bare.treebuilder(None).unwrap().write().unwrap()).unwrap();
        let parent = bare.find_commit(c2).unwrap();
        let theirs = bare
            .commit(Some(&format!("refs/heads/{branch}")), &sig, &sig, "theirs", &tree, &[&parent])
            .unwrap();

        rewrite_last_commit(&t);
        let err = push_head(&t, true).unwrap_err().to_string();
        assert!(err.contains("changed since the last fetch"), "{err}");
        assert_eq!(tip(&bare, &branch), theirs, "the lease protects their commit");
    }
}
