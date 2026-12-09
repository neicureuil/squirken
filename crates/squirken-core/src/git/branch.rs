//! Branch listing and lifecycle (create / switch / delete) plus ref collection.

use std::collections::HashMap;
use std::sync::{LazyLock, Mutex};

use git2::{BranchType, Oid, Repository};

use super::{GitError, RefKind, RefLabel, Result};

/// Whether a branch lives locally or on a remote.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BranchKind {
    Local,
    Remote,
}

/// A branch entry for the sidebar.
#[derive(Debug, Clone)]
pub struct BranchInfo {
    /// Short name, e.g. `main` or `feature/graph-engine`.
    pub name: String,
    pub kind: BranchKind,
    pub is_head: bool,
    /// Commits ahead of the configured upstream.
    pub ahead: usize,
    /// Commits behind the configured upstream.
    pub behind: usize,
    /// Hex oid the branch points at, if resolvable.
    pub target: Option<String>,
}

/// Lists local and remote branches. Local branches come first, HEAD-marked,
/// each with ahead/behind counts relative to its upstream.
pub fn list(repo: &Repository) -> Result<Vec<BranchInfo>> {
    let head_oid = repo.head().ok().and_then(|h| h.target());
    let mut out = Vec::new();

    for kind in [BranchType::Local, BranchType::Remote] {
        for entry in repo.branches(Some(kind))? {
            let (branch, _) = entry?;
            let name = match branch.name()? {
                Some(n) => n.to_string(),
                None => continue, // non-utf8 ref name
            };
            // The synthetic `origin/HEAD` symbolic ref is noise in the list.
            if name.ends_with("/HEAD") {
                continue;
            }
            let target = branch.get().target();
            let is_head = matches!((kind, target, head_oid), (BranchType::Local, Some(t), Some(h)) if t == h)
                && branch.is_head();

            let (ahead, behind) = match kind {
                BranchType::Local => upstream_delta(repo, &branch).unwrap_or((0, 0)),
                BranchType::Remote => (0, 0),
            };

            out.push(BranchInfo {
                name,
                kind: match kind {
                    BranchType::Local => BranchKind::Local,
                    BranchType::Remote => BranchKind::Remote,
                },
                is_head,
                ahead,
                behind,
                target: target.map(|o| o.to_string()),
            });
        }
    }

    let kind_rank = |k: BranchKind| match k {
        BranchKind::Local => 0u8,
        BranchKind::Remote => 1,
    };
    out.sort_by(|a, b| {
        // Local before remote, then alphabetical. The order is deliberately
        // independent of HEAD so switching branches never reshuffles the list.
        kind_rank(a.kind)
            .cmp(&kind_rank(b.kind))
            .then_with(|| a.name.cmp(&b.name))
    });
    Ok(out)
}

fn upstream_delta(repo: &Repository, branch: &git2::Branch) -> Option<(usize, usize)> {
    let local = branch.get().target()?;
    let upstream = branch.upstream().ok()?;
    let up = upstream.get().target()?;
    ahead_behind(repo, local, up).ok()
}

/// Entries kept by [`ahead_behind`]'s cache before it starts over.
const AHEAD_BEHIND_CACHE: usize = 1024;

/// (ahead, behind) per (local, upstream) commit pair.
type AheadBehindCache = HashMap<(Oid, Oid), (usize, usize)>;

/// `graph_ahead_behind`, remembered per pair of commits: the answer never changes for given oids.
pub(crate) fn ahead_behind(repo: &Repository, local: Oid, upstream: Oid) -> Result<(usize, usize)> {
    static CACHE: LazyLock<Mutex<AheadBehindCache>> = LazyLock::new(Mutex::default);
    let cached = CACHE.lock().ok().and_then(|c| c.get(&(local, upstream)).copied());
    if let Some(counts) = cached {
        return Ok(counts);
    }
    let counts = repo.graph_ahead_behind(local, upstream)?;
    if let Ok(mut cache) = CACHE.lock() {
        if cache.len() >= AHEAD_BEHIND_CACHE {
            cache.clear();
        }
        cache.insert((local, upstream), counts);
    }
    Ok(counts)
}

/// Collect every ref decoration keyed by the commit oid it points to, so the
/// graph can stamp pills onto rows. Also marks which oid is HEAD.
pub fn decorations(repo: &Repository) -> Result<HashMap<Oid, Vec<RefLabel>>> {
    let mut map: HashMap<Oid, Vec<RefLabel>> = HashMap::new();

    let head_oid = repo.head().ok().and_then(|h| h.target());
    let head_branch = repo
        .head()
        .ok()
        .filter(|h| h.is_branch())
        .and_then(|h| h.shorthand().ok().map(str::to_string));

    for kind in [BranchType::Local, BranchType::Remote] {
        for entry in repo.branches(Some(kind))? {
            let (branch, _) = entry?;
            // The current branch is rendered once, as the HEAD pill added below;
            // skip it here so it isn't also drawn as a plain local-branch pill.
            if matches!(kind, BranchType::Local) && branch.is_head() {
                continue;
            }
            let Some(oid) = branch.get().target() else {
                continue;
            };
            let Some(name) = branch.name()?.map(str::to_string) else {
                continue;
            };
            if name.ends_with("/HEAD") {
                continue;
            }
            let ref_kind = match kind {
                BranchType::Local => RefKind::LocalBranch,
                BranchType::Remote => RefKind::RemoteBranch,
            };
            map.entry(oid).or_default().push(RefLabel {
                name,
                kind: ref_kind,
                synced: false,
            });
        }
    }

    // Tags (lightweight + annotated).
    repo.tag_foreach(|oid, name_bytes| {
        if let Ok(name) = std::str::from_utf8(name_bytes) {
            let short = name.strip_prefix("refs/tags/").unwrap_or(name).to_string();
            // Peel annotated tags (even a tag of a tag) down to the commit they decorate.
            let target = repo
                .find_tag(oid)
                .ok()
                .and_then(|t| t.as_object().peel_to_commit().ok())
                .map(|c| c.id())
                .unwrap_or(oid);
            map.entry(target).or_default().push(RefLabel {
                name: short,
                kind: RefKind::Tag,
                synced: false,
            });
        }
        true
    })?;

    // HEAD pill sits at the front of its commit's decorations. On a branch it
    // carries the branch name; when detached it's a plain "HEAD" marker so the
    // graph still shows where we are.
    if let Some(oid) = head_oid {
        let name = head_branch.unwrap_or_else(|| "HEAD".to_string());
        let labels = map.entry(oid).or_default();
        labels.insert(
            0,
            RefLabel {
                name,
                kind: RefKind::Head,
                synced: false,
            },
        );
    }

    // Merge a remote branch into its local counterpart when both sit on the same
    // commit: drop the remote pill and flag the local/HEAD one as synced, so the
    // graph shows one pill (with a cloud) instead of two.
    let remotes = remote_names(repo);
    for labels in map.values_mut() {
        let remote_names: Vec<String> = labels
            .iter()
            .filter(|l| l.kind == RefKind::RemoteBranch)
            .map(|l| strip_remote(&remotes, &l.name).to_string())
            .collect();
        for label in labels.iter_mut() {
            if matches!(label.kind, RefKind::Head | RefKind::LocalBranch)
                && remote_names.contains(&label.name)
            {
                label.synced = true;
            }
        }
        // Remove remote labels whose local counterpart is present on this commit.
        let locals: Vec<String> = labels
            .iter()
            .filter(|l| matches!(l.kind, RefKind::Head | RefKind::LocalBranch))
            .map(|l| l.name.clone())
            .collect();
        labels.retain(|l| {
            l.kind != RefKind::RemoteBranch
                || !locals.contains(&strip_remote(&remotes, &l.name).to_string())
        });
    }

    Ok(map)
}

/// Create a new branch at the commit currently pointed to by HEAD.
pub fn create(repo: &Repository, name: &str) -> Result<()> {
    let name = name.trim();
    if name.is_empty() {
        return Err(GitError::Message("branch name is empty".into()));
    }
    let commit = repo
        .head()?
        .peel_to_commit()
        .map_err(|_| GitError::Message("HEAD has no commit yet".into()))?;
    repo.branch(name, &commit, false)?;
    Ok(())
}

/// Create a new branch at an arbitrary commit (`rev` is any revspec, e.g. a hex
/// oid). Does not move HEAD.
pub fn create_at(repo: &Repository, name: &str, rev: &str) -> Result<()> {
    let name = name.trim();
    if name.is_empty() {
        return Err(GitError::Message("branch name is empty".into()));
    }
    let commit = repo
        .revparse_single(rev)?
        .peel_to_commit()
        .map_err(|_| GitError::Message("target is not a commit".into()))?;
    repo.branch(name, &commit, false)?;
    Ok(())
}

/// Check out an arbitrary commit, moving HEAD to it in detached state (no branch
/// is created or moved). Returns `WouldConflict` rather than `Err` when local
/// changes block it, so the caller can offer to auto-stash.
pub fn checkout_commit(repo: &Repository, rev: &str) -> Result<SwitchOutcome> {
    let obj = repo.revparse_single(rev)?;
    let commit = obj.peel_to_commit()?;
    let oid = commit.id();
    let mut checkout = git2::build::CheckoutBuilder::new();
    checkout.safe();
    match repo.checkout_tree(commit.as_object(), Some(&mut checkout)) {
        Ok(()) => {
            repo.set_head_detached(oid)?;
            Ok(SwitchOutcome::Switched)
        }
        Err(e) if is_checkout_conflict(&e) => Ok(SwitchOutcome::WouldConflict),
        Err(e) => Err(e.into()),
    }
}

/// Result of attempting a (non-forced) checkout.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SwitchOutcome {
    /// HEAD and the working tree were updated.
    Switched,
    /// Local changes would be overwritten; the caller can offer to auto-stash.
    WouldConflict,
}

/// True when a checkout failed specifically because it would clobber local
/// changes (libgit2 returns `GIT_ECONFLICT` for a safe checkout in that case).
pub fn is_checkout_conflict(e: &git2::Error) -> bool {
    e.code() == git2::ErrorCode::Conflict
}

/// Check out a local branch by short name, updating both HEAD and the work tree.
/// Returns `WouldConflict` (rather than `Err`) when local changes block it.
pub fn switch(repo: &Repository, name: &str) -> Result<SwitchOutcome> {
    let refname = format!("refs/heads/{name}");
    let obj = repo.revparse_single(&refname)?;
    // Update the work tree first; only move HEAD if it succeeds.
    let mut checkout = git2::build::CheckoutBuilder::new();
    checkout.safe();
    match repo.checkout_tree(&obj, Some(&mut checkout)) {
        Ok(()) => {
            repo.set_head(&refname)?;
            Ok(SwitchOutcome::Switched)
        }
        Err(e) if is_checkout_conflict(&e) => Ok(SwitchOutcome::WouldConflict),
        Err(e) => Err(e.into()),
    }
}

/// Derive the local branch name for a remote-tracking branch by dropping the
/// remote name (the first path segment): `origin/feature/x` → `feature/x`.
pub fn local_name_for_remote(remote_name: &str) -> &str {
    remote_name
        .split_once('/')
        .map(|(_, rest)| rest)
        .unwrap_or(remote_name)
}

/// `local_name_for_remote` that knows the repository's remotes, so a remote
/// named `team/origin` is stripped whole.
pub fn local_name_in(repo: &Repository, remote_name: &str) -> String {
    strip_remote(&remote_names(repo), remote_name).to_string()
}

/// The name local branch `name`'s upstream has on its remote (`origin/feature/x` → `feature/x`).
pub fn upstream_of(repo: &Repository, name: &str) -> Result<Option<String>> {
    let branch = repo.find_branch(name, BranchType::Local)?;
    let Ok(upstream) = branch.upstream() else { return Ok(None) };
    Ok(upstream.name()?.map(|n| local_name_in(repo, n)))
}

fn remote_names(repo: &Repository) -> Vec<String> {
    repo.remotes()
        .map(|names| names.iter().filter_map(|n| n.ok().flatten().map(str::to_string)).collect())
        .unwrap_or_default()
}

/// Drop the longest known remote name prefix, else the first segment.
fn strip_remote<'a>(remotes: &[String], remote_name: &'a str) -> &'a str {
    remotes
        .iter()
        .filter_map(|r| remote_name.strip_prefix(r.as_str())?.strip_prefix('/'))
        .min_by_key(|rest| rest.len())
        .unwrap_or_else(|| local_name_for_remote(remote_name))
}

/// Check out a remote-tracking branch. Creates (or reuses) a local branch that
/// tracks it, then switches to that local branch — mirroring `git checkout
/// <remote>/<branch>`. Returns the local name alongside the switch outcome so
/// the caller can drive the same auto-stash flow as a plain switch.
pub fn checkout_remote(repo: &Repository, remote_name: &str) -> Result<(String, SwitchOutcome)> {
    let local = local_name_in(repo, remote_name);

    // Reuse an existing local branch of that name; otherwise create one at the
    // remote tip and wire up its upstream (best-effort).
    if repo.find_branch(&local, BranchType::Local).is_err() {
        let remote_ref = repo.find_branch(remote_name, BranchType::Remote)?;
        let commit = remote_ref.get().peel_to_commit()?;
        let mut branch = repo.branch(&local, &commit, false)?;
        let _ = branch.set_upstream(Some(remote_name));
    }

    let outcome = switch(repo, &local)?;
    Ok((local, outcome))
}

/// Delete a local branch. Refuses to delete the currently checked-out branch.
pub fn delete(repo: &Repository, name: &str) -> Result<()> {
    let mut branch = repo.find_branch(name, BranchType::Local)?;
    if branch.is_head() {
        return Err(GitError::Message(
            "cannot delete the checked-out branch".into(),
        ));
    }
    branch.delete()?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    #[test]
    fn remote_names_with_slashes_and_nested_tags() {
        let t = TestRepo::new();
        let c = t.commit_file("a", "1", "c1");
        t.repo.remote("team/origin", "https://example.com/x.git").unwrap();
        assert_eq!(local_name_in(&t.repo, "team/origin/feature/x"), "feature/x");
        assert_eq!(local_name_in(&t.repo, "origin/main"), "main");
        let head = t.repo.head().unwrap().shorthand().unwrap().to_string();
        assert_eq!(upstream_of(&t.repo, &head).unwrap(), None);
        t.repo.reference("refs/remotes/team/origin/feature/x", c, false, "test").unwrap();
        t.repo.find_branch(&head, BranchType::Local).unwrap().set_upstream(Some("team/origin/feature/x")).unwrap();
        assert_eq!(upstream_of(&t.repo, &head).unwrap().as_deref(), Some("feature/x"));

        let sig = t.repo.signature().unwrap();
        let obj = t.repo.find_object(c, None).unwrap();
        let inner = t.repo.tag("inner", &obj, &sig, "inner", false).unwrap();
        let inner = t.repo.find_object(inner, None).unwrap();
        t.repo.tag("outer", &inner, &sig, "outer", false).unwrap();
        let decos = decorations(&t.repo).unwrap();
        let on_commit: Vec<_> = decos[&c].iter().map(|l| l.name.as_str()).collect();
        assert!(on_commit.contains(&"inner") && on_commit.contains(&"outer"), "{on_commit:?}");
    }

    #[test]
    fn checkout_commit_detaches_head() {
        let t = TestRepo::new();
        let first = t.commit_file("a.txt", "1", "first");
        t.commit_file("a.txt", "2", "second");

        let outcome = checkout_commit(&t.repo, &first.to_string()).unwrap();
        assert_eq!(outcome, SwitchOutcome::Switched);
        assert!(t.repo.head_detached().unwrap(), "HEAD is detached");
        assert_eq!(
            t.repo.head().unwrap().peel_to_commit().unwrap().id(),
            first,
            "HEAD points at the chosen commit",
        );

        // The graph must still show where HEAD is: a plain "HEAD" marker.
        let decos = decorations(&t.repo).unwrap();
        let labels = decos.get(&first).expect("detached commit decorated");
        assert!(
            labels.iter().any(|l| l.kind == RefKind::Head && l.name == "HEAD"),
            "detached HEAD shows a HEAD marker",
        );
    }

    #[test]
    fn create_at_makes_branch_without_moving_head() {
        let t = TestRepo::new();
        let first = t.commit_file("a.txt", "1", "first");
        let second = t.commit_file("a.txt", "2", "second");

        create_at(&t.repo, "from-first", &first.to_string()).unwrap();
        let b = t.repo.find_branch("from-first", BranchType::Local).unwrap();
        assert_eq!(b.get().target(), Some(first), "branch sits on the target commit");
        // HEAD didn't move.
        assert_eq!(
            t.repo.head().unwrap().peel_to_commit().unwrap().id(),
            second,
        );
    }

    #[test]
    fn lists_and_marks_head() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "init");
        t.branch("feature/x");
        let branches = list(&t.repo).unwrap();
        assert!(branches.iter().any(|b| b.name == "feature/x"));
        let head = branches.iter().filter(|b| b.is_head).count();
        assert_eq!(head, 1, "exactly one HEAD branch");
    }

    #[test]
    fn create_switch_delete_cycle() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "init");
        create(&t.repo, "topic").unwrap();
        switch(&t.repo, "topic").unwrap();
        assert_eq!(
            t.repo.head().unwrap().shorthand().ok(),
            Some("topic"),
            "HEAD moved to topic"
        );
        // Can't delete the current branch...
        assert!(delete(&t.repo, "topic").is_err());
        // ...but we can switch away and then delete it.
        switch(&t.repo, "master").or_else(|_| switch(&t.repo, "main")).unwrap();
        delete(&t.repo, "topic").unwrap();
        assert!(!list(&t.repo).unwrap().iter().any(|b| b.name == "topic"));
    }

    #[test]
    fn local_name_strips_remote_prefix() {
        assert_eq!(local_name_for_remote("origin/feature/x"), "feature/x");
        assert_eq!(local_name_for_remote("upstream/main"), "main");
        // No slash → returned unchanged.
        assert_eq!(local_name_for_remote("weird"), "weird");
    }

    #[test]
    fn decorations_include_head() {
        let t = TestRepo::new();
        let oid = t.commit_file("a.txt", "1", "init");
        let decos = decorations(&t.repo).unwrap();
        let labels = decos.get(&oid).expect("head commit decorated");
        assert!(labels.iter().any(|l| l.kind == RefKind::Head));
    }

    #[test]
    fn local_and_remote_at_same_commit_merge() {
        let t = TestRepo::new();
        let oid = t.commit_file("a.txt", "1", "init");
        // A remote-tracking branch on HEAD's commit (cover both default names).
        t.repo
            .reference("refs/remotes/origin/master", oid, true, "test")
            .unwrap();
        t.repo
            .reference("refs/remotes/origin/main", oid, true, "test")
            .unwrap();

        let decos = decorations(&t.repo).unwrap();
        let labels = decos.get(&oid).expect("commit decorated");

        let head = labels.iter().find(|l| l.kind == RefKind::Head).expect("head pill");
        assert!(head.synced, "HEAD flagged as synced with its remote");
        assert!(
            !labels.iter().any(|l| l.kind == RefKind::RemoteBranch
                && local_name_for_remote(&l.name) == head.name),
            "the remote counterpart is merged away, not a separate pill",
        );
    }

    #[test]
    fn head_branch_not_duplicated() {
        let t = TestRepo::new();
        let oid = t.commit_file("a.txt", "1", "init");
        let decos = decorations(&t.repo).unwrap();
        let labels = decos.get(&oid).expect("head commit decorated");

        // No ref name appears twice on the same commit.
        let mut names: Vec<&str> = labels.iter().map(|l| l.name.as_str()).collect();
        names.sort_unstable();
        let total = names.len();
        names.dedup();
        assert_eq!(names.len(), total, "no duplicate pills on the head commit");

        // The current branch shows as the HEAD pill, not also a local-branch one.
        let head = labels
            .iter()
            .find(|l| l.kind == RefKind::Head)
            .expect("head pill present");
        assert!(
            !labels
                .iter()
                .any(|l| l.kind == RefKind::LocalBranch && l.name == head.name),
            "current branch not also drawn as a plain local-branch pill",
        );
    }
}
