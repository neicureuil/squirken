//! Filesystem watcher for the open repository, so edits, commits and checkouts
//! made outside the app (an IDE, a terminal) show up without a manual refresh.
//!
//! `notify` reports raw events from an OS thread; they're forwarded through a
//! `tokio` channel into a `runtime::channel` stream (the same bridge shape as
//! `transfer`), debounced so an editor's save burst becomes one update,
//! and boiled down to what the app must redo: re-read the working tree
//! (cheap) or reload the whole repository (refs moved).

use std::collections::{HashMap, HashSet};
use std::ffi::OsString;
use std::path::{Component, Path, PathBuf};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

use futures::{SinkExt, Stream};
use notify::event::ModifyKind;
use notify::{EventKind, RecursiveMode, Watcher};
use tokio::sync::mpsc::error::TrySendError;

use crate::runtime;

/// Quiet period that closes a burst of filesystem events.
const DEBOUNCE: Duration = Duration::from_millis(200);

/// What a burst of filesystem events means for the app.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RepoChange {
    /// Working-tree files or the index changed: re-read status and the diff.
    WorkingTree,
    /// HEAD or a ref moved (commit, checkout, fetch…): reload everything.
    Refs,
}

#[derive(Debug, Clone)]
pub enum WatchEvent {
    Changed(RepoChange),
    /// The watcher couldn't start; the app falls back to polling.
    Failed(String),
}

/// Where a repository lives on disk: the working tree, its git dir (`.git`, or
/// `.git/worktrees/<name>` / `.git/modules/<name>` for a linked worktree or a
/// submodule, whose `.git` is a file) and the common dir holding shared refs.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RepoDirs {
    pub workdir: PathBuf,
    pub gitdir: PathBuf,
    pub commondir: PathBuf,
}

impl RepoDirs {
    /// The plain layout: `<root>/.git` holds everything.
    pub fn plain(root: &Path) -> Self {
        let gitdir = root.join(".git");
        RepoDirs { workdir: root.to_path_buf(), commondir: gitdir.clone(), gitdir }
    }

    fn of(repo: &git2::Repository, root: &Path) -> Self {
        let plain = Self::plain(root);
        let same = |a: &Path, b: &Path| a.canonicalize().ok().is_some_and(|a| b.canonicalize().ok() == Some(a));
        // Keep `root`'s spelling when the layout is plain: notify reports paths under what it watches.
        if same(repo.path(), &plain.gitdir) && same(repo.commondir(), &plain.gitdir) {
            return plain;
        }
        let trim = |p: &Path| p.components().collect::<PathBuf>();
        RepoDirs {
            workdir: root.to_path_buf(),
            gitdir: trim(repo.path()),
            commondir: trim(repo.commondir()),
        }
    }
}

/// Classify one changed path: in the git dir only the index, HEADs, refs and rebase state count (callers filter ignored paths).
pub fn classify(dirs: &RepoDirs, path: &Path) -> Option<RepoChange> {
    let git_file = |rel: &Path| -> Option<String> {
        let inner = rel.to_string_lossy().replace('\\', "/");
        (!inner.ends_with(".lock")).then_some(inner)
    };
    if let Ok(rel) = path.strip_prefix(&dirs.gitdir) {
        let inner = git_file(rel)?;
        let operation = (inner.ends_with("_HEAD") && inner != "FETCH_HEAD")
            || ["rebase-merge", "rebase-apply"].iter().any(|d| inner == *d || inner.starts_with(&format!("{d}/")));
        return if inner == "index" {
            Some(RepoChange::WorkingTree)
        } else if inner == "HEAD" || inner == "packed-refs" || inner.starts_with("refs") || operation {
            Some(RepoChange::Refs)
        } else {
            None
        };
    }
    if let Ok(rel) = path.strip_prefix(&dirs.commondir) {
        let inner = git_file(rel)?;
        return (inner == "packed-refs" || inner.starts_with("refs")).then_some(RepoChange::Refs);
    }
    let rel = path.strip_prefix(&dirs.workdir).ok()?;
    match rel.components().next() {
        None => None,
        // A `.git` that isn't the git dir: a worktree's / submodule's pointer file.
        Some(Component::Normal(first)) if first == ".git" => None,
        Some(_) => Some(RepoChange::WorkingTree),
    }
}

/// inotify costs a watch per directory: watch them one by one, ignored ones left out (recursion is cheap elsewhere).
const WATCH_EACH_DIR: bool = cfg!(target_os = "linux");

/// Raw events waiting for the debounce; past that they are dropped (the burst reloads anyway).
const QUEUE: usize = 4096;

/// Watch the repository whose working directory is `root` (and its git dir,
/// when that lives elsewhere), yielding one event per debounced burst that
/// matters (the strongest change in it).
pub fn watch(root: &Path) -> impl Stream<Item = WatchEvent> + use<> {
    let root = root.to_path_buf();
    runtime::channel(16, move |mut output: futures::channel::mpsc::Sender<WatchEvent>| async move {
        let (tx, mut rx) = tokio::sync::mpsc::channel(QUEUE);
        let overflowed = Arc::new(AtomicBool::new(false));
        let full = overflowed.clone();
        let watcher = notify::recommended_watcher(move |event: notify::Result<notify::Event>| {
            if let Err(TrySendError::Full(_)) = tx.try_send(event) {
                full.store(true, Ordering::Relaxed);
            }
        });
        let watcher = match watcher {
            Ok(w) => w,
            Err(e) => {
                let _ = output.send(WatchEvent::Failed(e.to_string())).await;
                return;
            }
        };
        // Setting up walks the tree and reads ignore rules: off the async worker, like each burst.
        let setup = tokio::task::spawn_blocking(move || Session::start(watcher, &root));
        let mut session = match setup.await {
            Ok(Ok(session)) => session,
            Ok(Err(e)) => {
                let _ = output.send(WatchEvent::Failed(e.to_string())).await;
                return;
            }
            Err(_) => return,
        };

        while let Some(first) = rx.recv().await {
            let mut burst = vec![first];
            let quiet = tokio::time::sleep(DEBOUNCE);
            tokio::pin!(quiet);
            loop {
                tokio::select! {
                    _ = &mut quiet => break,
                    next = rx.recv() => match next {
                        Some(event) => burst.push(event),
                        None => break,
                    },
                }
            }

            // A dropped event may have been a ref: reload everything.
            let dropped = overflowed.swap(false, Ordering::Relaxed);
            let job = tokio::task::spawn_blocking(move || {
                let change = session.burst(burst).map(|c| if dropped { Some(RepoChange::Refs) } else { c });
                (session, change)
            });
            let Ok((back, change)) = job.await else { break };
            session = back;
            match change {
                Ok(Some(change)) if output.send(WatchEvent::Changed(change)).await.is_err() => break,
                Err(e) => {
                    let _ = output.send(WatchEvent::Failed(e.to_string())).await;
                    break;
                }
                _ => {}
            }
        }
    })
}

/// The watcher and what classifying its events needs, handed to a blocking task per burst.
struct Session {
    watcher: notify::RecommendedWatcher,
    /// For the ignore rules (build output churns constantly).
    repo: Option<git2::Repository>,
    dirs: RepoDirs,
}

impl Session {
    fn start(mut watcher: notify::RecommendedWatcher, root: &Path) -> notify::Result<Self> {
        let repo = git2::Repository::open(root).ok();
        let dirs = repo.as_ref().map_or_else(|| RepoDirs::plain(root), |r| RepoDirs::of(r, root));
        let mut targets = Vec::new();
        if !WATCH_EACH_DIR {
            targets.push((root.to_path_buf(), RecursiveMode::Recursive));
        }
        if !dirs.gitdir.starts_with(root) {
            targets.push((dirs.gitdir.clone(), RecursiveMode::Recursive));
        } else if WATCH_EACH_DIR {
            // Only the files at its top (index, HEADs, rebase state) and its refs: objects churn.
            targets.push((dirs.gitdir.clone(), RecursiveMode::NonRecursive));
            targets.push((dirs.gitdir.join("refs"), RecursiveMode::Recursive));
        }
        if !dirs.commondir.starts_with(&dirs.gitdir) && !dirs.commondir.starts_with(root) {
            // Only its refs: the shared objects churn on every fetch / gc.
            targets.push((dirs.commondir.clone(), RecursiveMode::NonRecursive));
            targets.push((dirs.commondir.join("refs"), RecursiveMode::Recursive));
        }
        for (path, mode) in &targets {
            watcher.watch(path, *mode)?;
        }
        let mut session = Session { watcher, repo, dirs };
        if WATCH_EACH_DIR {
            session.watch_tree(root, true)?;
        }
        Ok(session)
    }

    /// The strongest change of a burst; on the way, new directories get watched.
    fn burst(&mut self, events: Vec<notify::Result<notify::Event>>) -> notify::Result<Option<RepoChange>> {
        let mut created = Vec::new();
        let mut paths = HashSet::new();
        for event in events.into_iter().filter_map(Result::ok) {
            if matches!(event.kind, EventKind::Access(_)) {
                continue;
            }
            let moved_in = matches!(event.kind, EventKind::Create(_) | EventKind::Modify(ModifyKind::Name(_)));
            if WATCH_EACH_DIR && moved_in {
                created.extend(event.paths.iter().filter(|p| p.is_dir()).cloned());
            }
            paths.extend(event.paths);
        }
        let mut ignored = IgnoreMemo::default();
        for dir in created {
            if classify(&self.dirs, &dir) == Some(RepoChange::WorkingTree)
                && !ignored.check(&self.dirs, self.repo.as_ref(), &dir)
            {
                self.watch_tree(&dir, false)?;
            }
        }
        Ok(strongest(&self.dirs, self.repo.as_ref(), paths, &mut ignored))
    }

    /// Watch `top` and every directory below it, one by one, leaving out `.git` and ignored ones (`strict`: `top` must be watchable).
    fn watch_tree(&mut self, top: &Path, strict: bool) -> notify::Result<()> {
        let mut pending = vec![top.to_path_buf()];
        while let Some(dir) = pending.pop() {
            match self.watcher.watch(&dir, RecursiveMode::NonRecursive) {
                // Past the OS limit nothing is reliable: the app falls back to polling.
                Err(e) if (strict && dir == top) || matches!(e.kind, notify::ErrorKind::MaxFilesWatch) => return Err(e),
                // Gone or unreadable meanwhile: nothing to watch there.
                Err(_) => continue,
                Ok(()) => {}
            }
            let Ok(entries) = std::fs::read_dir(&dir) else { continue };
            for entry in entries.flatten() {
                let path = entry.path();
                let is_dir = entry.file_type().is_ok_and(|t| t.is_dir());
                if is_dir && entry.file_name() != ".git" && !is_ignored(&self.dirs, self.repo.as_ref(), &path) {
                    pending.push(path);
                }
            }
        }
        Ok(())
    }
}

/// The strongest change among `paths`, leaving out gitignored working-tree files.
fn strongest(
    dirs: &RepoDirs,
    repo: Option<&git2::Repository>,
    paths: HashSet<PathBuf>,
    ignored: &mut IgnoreMemo,
) -> Option<RepoChange> {
    let mut best = None;
    for path in paths {
        match classify(dirs, &path) {
            Some(RepoChange::Refs) => return Some(RepoChange::Refs),
            Some(RepoChange::WorkingTree) if !ignored.check(dirs, repo, &path) => best = Some(RepoChange::WorkingTree),
            _ => {}
        }
    }
    best
}

/// Ignore verdicts of a burst's top-level entries: a whole ignored `target/` costs one lookup.
#[derive(Default)]
struct IgnoreMemo(HashMap<OsString, bool>);

impl IgnoreMemo {
    fn check(&mut self, dirs: &RepoDirs, repo: Option<&git2::Repository>, path: &Path) -> bool {
        let Some(first) = path.strip_prefix(&dirs.workdir).ok().and_then(|rel| rel.components().next()) else {
            return false;
        };
        let top = dirs.workdir.join(first);
        let top_ignored =
            *self.0.entry(first.as_os_str().to_os_string()).or_insert_with(|| is_ignored(dirs, repo, &top));
        top_ignored || (top != path && is_ignored(dirs, repo, path))
    }
}

/// Whether the working-tree `path` is gitignored (never anything in the git dir).
fn is_ignored(dirs: &RepoDirs, repo: Option<&git2::Repository>, path: &Path) -> bool {
    !path.starts_with(&dirs.gitdir)
        && repo.is_some_and(|r| {
            path.strip_prefix(&dirs.workdir).is_ok_and(|rel| r.is_path_ignored(rel).unwrap_or(false))
        })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn classifies_worktree_index_and_refs() {
        let root = Path::new("/repo");
        let dirs = RepoDirs::plain(root);
        let classify = |_: &Path, p: &Path| super::classify(&dirs, p);
        let c = |p: &str| classify(root, &root.join(p));
        assert_eq!(c("src/main.rs"), Some(RepoChange::WorkingTree));
        assert_eq!(c(".git/index"), Some(RepoChange::WorkingTree));
        assert_eq!(c(".git/HEAD"), Some(RepoChange::Refs));
        assert_eq!(c(".git/refs/heads/main"), Some(RepoChange::Refs));
        assert_eq!(c(".git/packed-refs"), Some(RepoChange::Refs));
        for op in [".git/MERGE_HEAD", ".git/CHERRY_PICK_HEAD", ".git/REVERT_HEAD", ".git/rebase-merge", ".git/rebase-apply/next"] {
            assert_eq!(c(op), Some(RepoChange::Refs), "{op}");
        }
        assert_eq!(c(".git/FETCH_HEAD"), None);
        // Churn inside .git, and paths outside the repo, don't count.
        assert_eq!(c(".git/objects/ab/cdef"), None);
        assert_eq!(c(".git/logs/HEAD"), None);
        assert_eq!(c(".git/index.lock"), None);
        assert_eq!(c(".git/refs/heads/main.lock"), None);
        assert_eq!(classify(root, Path::new("/elsewhere/file")), None);
        assert_eq!(classify(root, root), None);
    }

    #[test]
    fn linked_worktree_watches_its_own_and_the_common_git_dir() {
        let dirs = RepoDirs {
            workdir: "/wt".into(),
            gitdir: "/main/.git/worktrees/wt".into(),
            commondir: "/main/.git".into(),
        };
        let c = |p: &str| classify(&dirs, Path::new(p));
        assert_eq!(c("/wt/src/lib.rs"), Some(RepoChange::WorkingTree));
        assert_eq!(c("/wt/.git"), None, "the pointer file");
        assert_eq!(c("/main/.git/worktrees/wt/HEAD"), Some(RepoChange::Refs));
        assert_eq!(c("/main/.git/worktrees/wt/index"), Some(RepoChange::WorkingTree));
        assert_eq!(c("/main/.git/refs/heads/main"), Some(RepoChange::Refs));
        assert_eq!(c("/main/.git/packed-refs"), Some(RepoChange::Refs));
        assert_eq!(c("/main/.git/HEAD"), None, "the main worktree's HEAD");
        assert_eq!(c("/main/.git/objects/ab/cd"), None);
    }

    #[test]
    fn a_burst_skips_ignored_paths_and_stops_at_refs() {
        let t = crate::git::testutil::TestRepo::new();
        t.commit_file(".gitignore", "target/\n*.log\n", "ignore");
        std::fs::create_dir_all(t.path().join("target/debug")).unwrap();
        let dirs = RepoDirs::of(&t.repo, t.path());
        let burst = |paths: &[&str]| {
            let paths = paths.iter().map(|p| t.path().join(p)).collect();
            strongest(&dirs, Some(&t.repo), paths, &mut IgnoreMemo::default())
        };
        assert_eq!(burst(&["target/debug/a.o", "target/b", "src/x.log"]), None);
        assert_eq!(burst(&["target/debug/a.o", "src/main.rs"]), Some(RepoChange::WorkingTree));
        assert_eq!(burst(&["src/main.rs", ".git/HEAD"]), Some(RepoChange::Refs));
    }
}
