//! Filesystem watcher for the open repository, so edits, commits and checkouts
//! made outside the app (an IDE, a terminal) show up without a manual refresh.
//!
//! `notify` reports raw events from an OS thread; they're forwarded through a
//! `tokio` channel into a `runtime::channel` stream (the same bridge shape as
//! `transfer`), debounced so an editor's save burst becomes one update,
//! and boiled down to what the app must redo: re-read the working tree
//! (cheap) or reload the whole repository (refs moved).

use std::path::{Component, Path, PathBuf};
use std::time::Duration;

use futures::{SinkExt, Stream};
use notify::{EventKind, RecursiveMode, Watcher};

use crate::runtime;

/// Quiet period that closes a burst of filesystem events.
const DEBOUNCE: Duration = Duration::from_millis(200);

/// What a burst of filesystem events means for the app.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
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

/// Classify one changed path. In the git dir only the index and refs matter;
/// objects, logs and lock files are churn. (Gitignored working-tree paths are
/// filtered separately: that needs the repository's ignore rules.)
pub fn classify(dirs: &RepoDirs, path: &Path) -> Option<RepoChange> {
    let git_file = |rel: &Path| -> Option<String> {
        let inner = rel.to_string_lossy().into_owned();
        (!inner.ends_with(".lock")).then_some(inner)
    };
    if let Ok(rel) = path.strip_prefix(&dirs.gitdir) {
        let inner = git_file(rel)?;
        return if inner == "index" {
            Some(RepoChange::WorkingTree)
        } else if inner == "HEAD"
            || inner == "packed-refs"
            || inner == "MERGE_HEAD"
            || inner.starts_with("refs")
        {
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

/// Watch the repository whose working directory is `root` (and its git dir,
/// when that lives elsewhere), yielding one event per debounced burst that
/// matters (the strongest change in it).
pub fn watch(root: &Path) -> impl Stream<Item = WatchEvent> + use<> {
    let root = root.to_path_buf();
    runtime::channel(16, move |mut output: futures::channel::mpsc::Sender<WatchEvent>| async move {
        // For the git dirs and the ignore rules (build output churns constantly).
        let mut repo = git2::Repository::open(&root).ok();
        let dirs = repo.as_ref().map_or_else(|| RepoDirs::plain(&root), |r| RepoDirs::of(r, &root));

        let (tx, mut rx) = tokio::sync::mpsc::unbounded_channel();
        let watcher = notify::recommended_watcher(move |event: notify::Result<notify::Event>| {
            let _ = tx.send(event);
        });
        let mut watcher = match watcher {
            Ok(w) => w,
            Err(e) => {
                let _ = output.send(WatchEvent::Failed(e.to_string())).await;
                return;
            }
        };
        let mut targets = vec![(root.clone(), RecursiveMode::Recursive)];
        if !dirs.gitdir.starts_with(&root) {
            targets.push((dirs.gitdir.clone(), RecursiveMode::Recursive));
        }
        if !dirs.commondir.starts_with(&dirs.gitdir) && !dirs.commondir.starts_with(&root) {
            // Only its refs: the shared objects churn on every fetch / gc.
            targets.push((dirs.commondir.clone(), RecursiveMode::NonRecursive));
            targets.push((dirs.commondir.join("refs"), RecursiveMode::Recursive));
        }
        for (path, mode) in &targets {
            if let Err(e) = watcher.watch(path, *mode) {
                let _ = output.send(WatchEvent::Failed(e.to_string())).await;
                return;
            }
        }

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

            let paths: Vec<PathBuf> = burst
                .into_iter()
                .filter_map(Result::ok)
                .filter(|event| !matches!(event.kind, EventKind::Access(_)))
                .flat_map(|event| event.paths)
                .collect();
            // Ignore rules read files: off the async worker, the repo handed there and back.
            let dirs = dirs.clone();
            let job = tokio::task::spawn_blocking(move || {
                let change = strongest(&dirs, repo.as_ref(), paths);
                (repo, change)
            });
            let Ok((back, change)) = job.await else { break };
            repo = back;
            if let Some(change) = change
                && output.send(WatchEvent::Changed(change)).await.is_err()
            {
                break;
            }
        }
        drop(watcher);
    })
}

/// The strongest change among `paths`, leaving out gitignored working-tree files.
fn strongest(dirs: &RepoDirs, repo: Option<&git2::Repository>, paths: Vec<PathBuf>) -> Option<RepoChange> {
    paths
        .into_iter()
        .filter_map(|path| {
            let change = classify(dirs, &path)?;
            let ignored = change == RepoChange::WorkingTree
                && !path.starts_with(&dirs.gitdir)
                && repo.is_some_and(|r| {
                    path.strip_prefix(&dirs.workdir)
                        .is_ok_and(|rel| r.is_path_ignored(rel).unwrap_or(false))
                });
            (!ignored).then_some(change)
        })
        .max()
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
    fn refs_outrank_worktree_in_a_burst() {
        assert!(RepoChange::Refs > RepoChange::WorkingTree);
    }
}
