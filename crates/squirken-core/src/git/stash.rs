//! Stash operations, plus the "auto-stash → switch → pop" convenience used when
//! a branch switch is blocked by local changes.

use std::collections::HashSet;
use std::path::Path;

use git2::{
    Index, IndexEntry, IndexTime, Oid, Repository, Signature, StashApplyOptions, StashFlags,
    build::CheckoutBuilder,
};

use super::merge::{self, Applied};
use super::repo::remove_if_present;
use super::{GitError, Result, short_oid};

/// What the auto-stash switch ended up doing.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AutoStashOutcome {
    /// Stashed, switched, and restored the changes cleanly.
    Restored,
    /// Switched, but restoring the changes conflicted — they're kept in a stash.
    SwitchedStashKept,
    /// There was nothing to stash after all; a plain switch happened.
    NothingToStash,
}

fn stasher(repo: &Repository) -> Result<Signature<'static>> {
    match repo.signature() {
        Ok(sig) => Ok(sig),
        // Fall back to a placeholder so stashing works without git identity.
        Err(_) => Signature::now("Squirken", "squirken@localhost").map_err(Into::into),
    }
}

/// One entry of `git stash list`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StashEntry {
    /// Position in the stash stack (`stash@{index}`), newest first.
    pub index: usize,
    /// The stash commit's hex oid (its diff is the stashed tracked changes).
    pub oid: String,
    /// The user's message, without git's "On branch:" / "WIP on branch:" prefix.
    pub message: String,
    /// The branch the stash was taken on, when the message records it.
    pub branch: Option<String>,
    /// Seconds since epoch (UTC).
    pub time: i64,
}

/// Every stash, newest first.
pub fn list(repo: &mut Repository) -> Result<Vec<StashEntry>> {
    let mut raw: Vec<(usize, String, Oid)> = Vec::new();
    repo.stash_foreach(|index, message, oid| {
        raw.push((index, message.to_string(), *oid));
        true
    })?;
    Ok(raw
        .into_iter()
        .map(|(index, message, oid)| {
            let (branch, message) = split_message(&message);
            let time = repo.find_commit(oid).map(|c| c.time().seconds()).unwrap_or(0);
            StashEntry { index, oid: oid.to_string(), message, branch, time }
        })
        .collect())
}

/// `"On main: msg"` / `"WIP on main: abc1234 subject"` → (Some("main"), "msg").
fn split_message(raw: &str) -> (Option<String>, String) {
    let rest = raw.strip_prefix("WIP on ").or_else(|| raw.strip_prefix("On "));
    match rest.and_then(|r| r.split_once(": ")) {
        Some((branch, msg)) => (Some(branch.to_string()), msg.to_string()),
        None => (None, raw.to_string()),
    }
}

/// Stash everything (`paths: None`, untracked included) or only `paths`, staged and unstaged parts alike.
pub fn save(repo_path: &Path, message: &str, paths: Option<&[String]>) -> Result<()> {
    let mut repo = Repository::open(repo_path)?;
    let message = message.trim();
    let Some(paths) = paths else {
        let sig = stasher(&repo)?;
        return match repo.stash_save2(
            &sig,
            (!message.is_empty()).then_some(message),
            Some(StashFlags::INCLUDE_UNTRACKED),
        ) {
            Ok(_) => Ok(()),
            Err(e) if e.code() == git2::ErrorCode::NotFound => {
                Err(GitError::Message("no local changes to stash".into()))
            }
            Err(e) => Err(e.into()),
        };
    };
    if paths.is_empty() {
        return Err(GitError::Message("select at least one file to stash".into()));
    }
    save_paths(&repo, message, paths)
}

/// Partial stash written by hand as git does (W, I, U commits): libgit2's resets the whole tree.
fn save_paths(repo: &Repository, message: &str, selected: &[String]) -> Result<()> {
    let head = repo
        .head()
        .map_err(|_| GitError::Message("commit something before stashing".into()))?;
    let head_commit = head.peel_to_commit()?;
    let head_tree = head_commit.tree()?;
    let branch = if head.is_branch() {
        head.shorthand().unwrap_or("(no branch)").to_string()
    } else {
        "(no branch)".to_string()
    };
    let subject = format!(
        "{} {}",
        short_oid(&head_commit.id()),
        head_commit.summary().ok().flatten().unwrap_or("")
    );
    let workdir = super::repo::workdir(repo)?;

    let (paths, untracked) = expand_selection(repo, selected)?;
    let mut real_index = repo.index()?;

    // I: HEAD with the selected paths as staged.
    let mut index = Index::new()?;
    index.read_tree(&head_tree)?;
    for p in &paths {
        match real_index.get_path(Path::new(p), 0) {
            Some(e) => index.add(&e)?,
            None => remove_quietly(&mut index, p),
        }
    }
    let i_tree = repo.find_tree(index.write_tree_to(repo)?)?;

    // W: I with the selected tracked paths as they are on disk.
    for p in paths.iter().filter(|p| !untracked.contains(*p)) {
        match disk_entry(repo, &workdir, p)? {
            Some(e) => index.add(&e)?,
            None => remove_quietly(&mut index, p),
        }
    }
    let w_tree = repo.find_tree(index.write_tree_to(repo)?)?;

    // U: just the selected untracked files.
    let u_tree = if untracked.is_empty() {
        None
    } else {
        let mut u = Index::new()?;
        for p in &untracked {
            if let Some(e) = disk_entry(repo, &workdir, p)? {
                u.add(&e)?;
            }
        }
        Some(repo.find_tree(u.write_tree_to(repo)?)?)
    };

    if w_tree.id() == head_tree.id() && i_tree.id() == head_tree.id() && u_tree.is_none() {
        return Err(GitError::Message("no local changes to stash".into()));
    }

    let sig = stasher(repo)?;
    let i_oid = repo.commit(None, &sig, &sig, &format!("index on {branch}: {subject}\n"), &i_tree, &[&head_commit])?;
    let i_commit = repo.find_commit(i_oid)?;
    let mut parents = vec![head_commit.clone(), i_commit];
    if let Some(u_tree) = &u_tree {
        let u_oid = repo.commit(None, &sig, &sig, &format!("untracked files on {branch}: {subject}\n"), u_tree, &[])?;
        parents.push(repo.find_commit(u_oid)?);
    }
    let msg = if message.is_empty() {
        format!("WIP on {branch}: {subject}")
    } else {
        format!("On {branch}: {message}")
    };
    let parent_refs: Vec<&git2::Commit> = parents.iter().collect();
    let w_oid = repo.commit(None, &sig, &sig, &format!("{msg}\n"), &w_tree, &parent_refs)?;

    store(repo, w_oid, &msg)?;

    // Now (and only now) take the selected paths back to HEAD.
    let mut in_head: Vec<&String> = Vec::new();
    for p in &paths {
        if head_tree.get_path(Path::new(p)).is_ok() {
            in_head.push(p);
        } else {
            remove_quietly(&mut real_index, p);
            remove_if_present(&workdir.join(p))?;
        }
    }
    real_index.write()?;
    if !in_head.is_empty() {
        let mut checkout = CheckoutBuilder::new();
        checkout.force();
        for p in &in_head {
            checkout.path(p.as_str());
        }
        repo.checkout_tree(head_tree.as_object(), Some(&mut checkout))?;
    }
    Ok(())
}

/// List the stash commit `oid` on top of the stash stack, like `git stash store`.
pub(crate) fn store(repo: &Repository, oid: Oid, message: &str) -> Result<()> {
    repo.reference("refs/stash", oid, true, message)?;
    // libgit2 only logs refs/stash once its reflog exists: write the first entry ourselves.
    let mut reflog = repo.reflog("refs/stash")?;
    if reflog.get(0).map(|e| e.id_new()) != Some(oid) {
        reflog.append(oid, &stasher(repo)?, Some(message))?;
        reflog.write()?;
    }
    Ok(())
}

/// Add both sides of any selected staged rename (half a rename can't be stashed); also list untracked paths.
fn expand_selection(repo: &Repository, selected: &[String]) -> Result<(Vec<String>, HashSet<String>)> {
    let mut out: Vec<String> = selected.to_vec();
    let chosen: HashSet<&str> = selected.iter().map(String::as_str).collect();
    let mut seen: HashSet<String> = selected.iter().cloned().collect();
    // Staged renames: HEAD → index only, no working-tree walk.
    let mut opts = git2::StatusOptions::new();
    opts.show(git2::StatusShow::Index).renames_head_to_index(true);
    for entry in repo.statuses(Some(&mut opts))?.iter() {
        let Some(delta) = entry.head_to_index() else { continue };
        let sides: Vec<String> = [delta.old_file().path(), delta.new_file().path()]
            .into_iter()
            .flatten()
            .map(|p| p.to_string_lossy().replace('\\', "/"))
            .collect();
        if sides.iter().any(|p| chosen.contains(p.as_str())) {
            out.extend(sides.into_iter().filter(|p| seen.insert(p.clone())));
        }
    }
    // Untracked files: only the selected paths are looked at.
    let mut opts = git2::StatusOptions::new();
    opts.include_untracked(true).recurse_untracked_dirs(true).disable_pathspec_match(true);
    for path in selected {
        opts.pathspec(path);
    }
    let untracked = repo
        .statuses(Some(&mut opts))?
        .iter()
        .filter(|e| e.status() == git2::Status::WT_NEW)
        .filter_map(|e| e.path().ok().map(str::to_string))
        .collect();
    Ok((out, untracked))
}

/// The index entry for `rel` as on disk (blob written to the odb), `None` if it is gone.
fn disk_entry(repo: &Repository, workdir: &Path, rel: &str) -> Result<Option<IndexEntry>> {
    let full = workdir.join(rel);
    let meta = match std::fs::symlink_metadata(&full) {
        Ok(m) => m,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(None),
        Err(e) => return Err(e.into()),
    };
    let (id, mode) = if meta.file_type().is_symlink() {
        let target = std::fs::read_link(&full)?;
        (repo.blob(target.to_string_lossy().as_bytes())?, 0o120000)
    } else {
        (repo.blob_path(&full)?, if is_executable(&meta) { 0o100755 } else { 0o100644 })
    };
    Ok(Some(IndexEntry {
        ctime: IndexTime::new(0, 0),
        mtime: IndexTime::new(0, 0),
        dev: 0,
        ino: 0,
        mode,
        uid: 0,
        gid: 0,
        file_size: 0,
        id,
        flags: rel.len().min(0xfff) as u16,
        flags_extended: 0,
        path: rel.as_bytes().to_vec(),
    }))
}

#[cfg(unix)]
fn is_executable(meta: &std::fs::Metadata) -> bool {
    use std::os::unix::fs::PermissionsExt;
    meta.permissions().mode() & 0o111 != 0
}

#[cfg(not(unix))]
fn is_executable(_meta: &std::fs::Metadata) -> bool {
    false
}

fn remove_quietly(index: &mut Index, path: &str) {
    let _ = index.remove_path(Path::new(path));
}

/// Re-apply stash `index` (guarded by its `oid`) with its staged part, `pop` then dropping it; conflicts as for `merge::merge`.
pub fn apply(repo_path: &Path, index: usize, oid: &str, pop: bool, stop: bool) -> Result<Applied> {
    let mut repo = Repository::open(repo_path)?;
    check_entry(&mut repo, index, oid)?;
    let conflicts = conflicts_with_head(&repo, oid)?;
    if conflicts == 0 {
        apply_index(&mut repo, index, pop)?;
        return Ok(Applied::Done);
    }
    // libgit2 would write the markers over local edits.
    if super::repo::has_tracked_changes(&repo)? {
        return Err(GitError::Message(
            "the stash conflicts with the current commit — commit or stash your changes to resolve it".into(),
        ));
    }
    if !stop {
        return Ok(Applied::WouldConflict(conflicts));
    }
    // Like `git stash apply`: the staged part is merged in too, and a conflicted pop keeps the stash.
    let mut opts = StashApplyOptions::new();
    opts.checkout_options(merge::conflict_checkout());
    repo.stash_apply(index, Some(&mut opts)).map_err(overwrite_error)?;
    merge::stopped(&repo)
}

fn overwrite_error(e: git2::Error) -> GitError {
    match e.code() {
        git2::ErrorCode::Conflict | git2::ErrorCode::MergeConflict | git2::ErrorCode::Exists => GitError::Message(
            "the stash would overwrite your local changes — commit or stash them first".into(),
        ),
        _ => e.into(),
    }
}

/// Apply a stash that doesn't conflict with HEAD.
fn apply_index(repo: &mut Repository, index: usize, pop: bool) -> Result<()> {
    let mut checkout = CheckoutBuilder::new();
    checkout.safe();
    let mut opts = StashApplyOptions::new();
    opts.reinstantiate_index().checkout_options(checkout);
    repo.stash_apply(index, Some(&mut opts)).map_err(overwrite_error)?;
    // Dropped only once applied, so a failure above always keeps the stash.
    if pop {
        repo.stash_drop(index)?;
    }
    Ok(())
}

/// How many files the stash's tracked changes clash with HEAD on (three-way merge from its base).
fn conflicts_with_head(repo: &Repository, oid: &str) -> Result<usize> {
    let stash = repo.find_commit(Oid::from_str(oid)?)?;
    let base = stash.parent(0)?.tree()?;
    let Ok(head) = repo.head().and_then(|h| h.peel_to_tree()) else {
        return Ok(0);
    };
    let merged = repo.merge_trees(&base, &head, &stash.tree()?, None)?;
    merge::conflict_count(&merged)
}

/// Delete stash `index` (see `apply` for `oid`).
pub fn drop(repo_path: &Path, index: usize, oid: &str) -> Result<()> {
    let mut repo = Repository::open(repo_path)?;
    check_entry(&mut repo, index, oid)?;
    repo.stash_drop(index)?;
    Ok(())
}

fn check_entry(repo: &mut Repository, index: usize, oid: &str) -> Result<()> {
    let current = list(repo)?;
    if current.get(index).map(|e| e.oid.as_str()) != Some(oid) {
        return Err(GitError::Message("the stash list changed — refresh and try again".into()));
    }
    Ok(())
}

/// Stash local changes (untracked included) out of the way; the stash's oid, `None` with nothing to stash.
pub(crate) fn save_auto(repo: &mut Repository) -> Result<Option<String>> {
    let sig = stasher(repo)?;
    match repo.stash_save2(&sig, Some("Squirken auto-stash"), Some(StashFlags::INCLUDE_UNTRACKED)) {
        Ok(oid) => Ok(Some(oid.to_string())),
        Err(e) if e.code() == git2::ErrorCode::NotFound => Ok(None),
        Err(e) => Err(e.into()),
    }
}

/// Restore the auto-stash `oid` and drop it; one that conflicts (or went missing) stays in the list.
pub(crate) fn pop_auto(repo: &mut Repository, oid: &str) -> AutoStashOutcome {
    let index = list(repo).ok().and_then(|l| l.into_iter().position(|e| e.oid == oid));
    // libgit2 would write conflict markers (and the pop drop the stash): a conflicting one stays.
    let clean = conflicts_with_head(repo, oid).is_ok_and(|n| n == 0);
    match index.filter(|_| clean).map(|i| apply_index(repo, i, true)) {
        Some(Ok(())) => AutoStashOutcome::Restored,
        _ => AutoStashOutcome::SwitchedStashKept,
    }
}

/// Stash local changes (untracked included), run `op`, then restore them on top of its result.
pub(crate) fn around(repo: &mut Repository, op: impl FnOnce(&Repository) -> Result<()>) -> Result<AutoStashOutcome> {
    let stashed = save_auto(repo)?;
    let done = op(repo);
    match (stashed, done) {
        (None, done) => done.map(|()| AutoStashOutcome::NothingToStash),
        // A failed `op` puts the changes back rather than leave them hidden in the stash.
        (Some(oid), Err(e)) => {
            pop_auto(repo, &oid);
            Err(e)
        }
        (Some(oid), Ok(())) => Ok(pop_auto(repo, &oid)),
    }
}

/// Stash local changes (including untracked) out of the way, check out `name`,
/// then restore the stash onto the new branch.
pub fn switch_autostash(repo_path: &Path, name: &str) -> Result<AutoStashOutcome> {
    let mut repo = Repository::open(repo_path)?;
    let refname = format!("refs/heads/{name}");
    around(&mut repo, |repo| {
        let obj = repo.revparse_single(&refname)?;
        let mut checkout = CheckoutBuilder::new();
        checkout.safe();
        repo.checkout_tree(&obj, Some(&mut checkout))?;
        repo.set_head(&refname)?;
        Ok(())
    })
}

/// Stash local changes, check out the commit `rev` (detached HEAD), then restore
/// the stash — the auto-stash flow for a "checkout commit" that's blocked by a
/// dirty working tree.
pub fn checkout_commit_autostash(repo_path: &Path, rev: &str) -> Result<AutoStashOutcome> {
    let mut repo = Repository::open(repo_path)?;
    around(&mut repo, |repo| {
        let commit = repo.revparse_single(rev)?.peel_to_commit()?;
        let mut checkout = CheckoutBuilder::new();
        checkout.safe();
        repo.checkout_tree(commit.as_object(), Some(&mut checkout))?;
        repo.set_head_detached(commit.id())?;
        Ok(())
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::branch::{self, SwitchOutcome};
    use crate::git::testutil::TestRepo;

    #[test]
    fn autostash_carries_changes_to_new_branch() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "L1\nL2\nL3\nL4\nL5\n", "init");

        // topic changes the last line, then we go back to the default branch.
        t.branch("topic");
        branch::switch(&t.repo, "topic").unwrap();
        t.commit_file("a.txt", "L1\nL2\nL3\nL4\nTOPIC\n", "topic edit");
        branch::switch(&t.repo, "master")
            .or_else(|_| branch::switch(&t.repo, "main"))
            .unwrap();

        // Local, uncommitted edit to the FIRST line on the default branch.
        std::fs::write(t.workdir().join("a.txt"), "LOCAL\nL2\nL3\nL4\nL5\n").unwrap();

        // A plain switch is blocked (a.txt is locally modified and differs on topic)...
        assert_eq!(
            branch::switch(&t.repo, "topic").unwrap(),
            SwitchOutcome::WouldConflict
        );

        // ...but auto-stash carries the edit across; non-overlapping lines merge.
        let outcome = switch_autostash(t.path(), "topic").unwrap();
        assert_eq!(outcome, AutoStashOutcome::Restored);
        assert_eq!(
            t.repo.head().unwrap().shorthand().ok(),
            Some("topic"),
            "now on topic",
        );
        let contents = std::fs::read_to_string(t.workdir().join("a.txt")).unwrap();
        assert_eq!(
            contents, "LOCAL\nL2\nL3\nL4\nTOPIC\n",
            "local first-line edit preserved on top of topic's last-line edit",
        );
    }

    #[test]
    fn failed_autostash_switch_restores_changes() {
        let mut t = TestRepo::new();
        t.commit_file("a.txt", "one\n", "init");
        std::fs::write(t.workdir().join("a.txt"), "local\n").unwrap();
        assert!(switch_autostash(t.path(), "no-such-branch").is_err());
        assert!(checkout_commit_autostash(t.path(), "no-such-rev").is_err());
        assert_eq!(std::fs::read_to_string(t.workdir().join("a.txt")).unwrap(), "local\n");
        assert!(list(&mut t.repo).unwrap().is_empty(), "nothing left hidden in the stash");
    }

    fn write(t: &TestRepo, rel: &str, contents: &str) {
        std::fs::write(t.workdir().join(rel), contents).unwrap();
    }

    fn read(t: &TestRepo, rel: &str) -> Option<String> {
        std::fs::read_to_string(t.workdir().join(rel)).ok()
    }

    #[test]
    fn save_list_pop_drop() {
        let mut t = TestRepo::new();
        t.commit_file("a.txt", "1\n", "init");

        assert!(save(t.path(), "", None).is_err(), "nothing to stash");

        write(&t, "a.txt", "2\n");
        crate::git::status::stage(&t.repo, "a.txt").unwrap();
        write(&t, "new.txt", "n");
        save(t.path(), "first", None).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("1\n"));
        assert_eq!(read(&t, "new.txt"), None, "untracked stashed too");

        write(&t, "a.txt", "3\n");
        save(t.path(), "  ", None).unwrap();

        let entries = list(&mut t.repo).unwrap();
        assert_eq!(entries.len(), 2);
        assert_eq!(entries[1].message, "first");
        assert!(entries[1].branch.is_some());
        assert_eq!(entries[0].index, 0);

        // Wrong oid for the index: refused.
        assert!(apply(t.path(), 0, &entries[1].oid, true, false).is_err());

        drop(t.path(), 0, &entries[0].oid).unwrap();
        let entries = list(&mut t.repo).unwrap();
        assert_eq!(entries.len(), 1);

        apply(t.path(), 0, &entries[0].oid, true, false).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("2\n"));
        assert_eq!(read(&t, "new.txt").as_deref(), Some("n"));
        assert!(list(&mut t.repo).unwrap().is_empty());
        // The staged part comes back staged.
        let st = t.repo.status_file(std::path::Path::new("a.txt")).unwrap();
        assert!(st.is_index_modified());
    }

    #[test]
    fn apply_conflict_keeps_everything() {
        let mut t = TestRepo::new();
        t.commit_file("a.txt", "1\n", "init");
        write(&t, "a.txt", "stashed\n");
        save(t.path(), "s", None).unwrap();
        t.commit_file("a.txt", "committed\n", "diverge");

        let e = list(&mut t.repo).unwrap().remove(0);
        assert_eq!(apply(t.path(), 0, &e.oid, true, false).unwrap(), Applied::WouldConflict(1));
        assert_eq!(read(&t, "a.txt").as_deref(), Some("committed\n"));
        assert_eq!(list(&mut t.repo).unwrap().len(), 1, "stash kept");

        // With a local edit in the way, resolving is refused.
        write(&t, "a.txt", "local\n");
        assert!(apply(t.path(), 0, &e.oid, false, false).is_err());
        assert!(apply(t.path(), 0, &e.oid, false, true).is_err());
        assert_eq!(read(&t, "a.txt").as_deref(), Some("local\n"));
    }

    #[test]
    fn a_conflicted_pop_stops_and_keeps_the_stash() {
        let mut t = TestRepo::new();
        t.commit_file("a.txt", "1\n", "init");
        write(&t, "a.txt", "stashed\n");
        save(t.path(), "s", None).unwrap();
        t.commit_file("a.txt", "committed\n", "diverge");

        let e = list(&mut t.repo).unwrap().remove(0);
        assert_eq!(apply(t.path(), 0, &e.oid, true, true).unwrap(), Applied::Stopped(1));
        assert!(read(&t, "a.txt").unwrap().contains("<<<<<<<"));
        assert_eq!(list(&mut t.repo).unwrap().len(), 1, "stash kept");
        let ongoing = merge::ongoing(&t.repo).unwrap().unwrap();
        assert_eq!(ongoing.op, merge::Operation::Conflicts);
        assert_eq!(ongoing.conflicts, ["a.txt"]);
    }

    #[test]
    fn apply_over_local_edit_keeps_everything() {
        let mut t = TestRepo::new();
        t.commit_file("a.txt", "1\n", "init");
        write(&t, "a.txt", "stashed\n");
        save(t.path(), "s", None).unwrap();
        write(&t, "a.txt", "local\n");
        let e = list(&mut t.repo).unwrap().remove(0);
        let r = apply(t.path(), 0, &e.oid, true, false);
        assert!(r.is_err());
        assert_eq!(read(&t, "a.txt").as_deref(), Some("local\n"));
        assert_eq!(list(&mut t.repo).unwrap().len(), 1, "stash kept");
    }

    #[test]
    fn partial_stash_takes_only_selected_paths() {
        let mut t = TestRepo::new();
        t.commit_file("a.txt", "a\n", "init");
        t.commit_file("b.txt", "b\n", "b");
        write(&t, "a.txt", "a2\n");
        crate::git::status::stage(&t.repo, "a.txt").unwrap();
        write(&t, "b.txt", "b2\n");
        write(&t, "new.txt", "n");
        write(&t, "other.txt", "o");

        let pick = vec!["a.txt".to_string(), "new.txt".to_string()];
        save(t.path(), "picked", Some(&pick)).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("a\n"));
        assert_eq!(read(&t, "new.txt"), None);
        assert_eq!(read(&t, "b.txt").as_deref(), Some("b2\n"), "unselected kept");
        assert_eq!(read(&t, "other.txt").as_deref(), Some("o"), "unselected untracked kept");

        let e = list(&mut t.repo).unwrap().remove(0);
        assert_eq!(e.message, "picked");
        assert!(e.branch.is_some());

        apply(t.path(), 0, &e.oid, true, false).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("a2\n"));
        assert_eq!(read(&t, "new.txt").as_deref(), Some("n"));
        assert!(t.repo.status_file(std::path::Path::new("a.txt")).unwrap().is_index_modified());

        assert!(save(t.path(), "", Some(&[])).is_err());
    }

    #[test]
    fn partial_stash_mixed_and_added_round_trip() {
        let mut t = TestRepo::new();
        t.commit_file("a.txt", "a\n", "init");
        // a.txt: staged "a2", working tree "a3". added.txt: new and staged.
        write(&t, "a.txt", "a2\n");
        crate::git::status::stage(&t.repo, "a.txt").unwrap();
        write(&t, "a.txt", "a3\n");
        write(&t, "added.txt", "x");
        crate::git::status::stage(&t.repo, "added.txt").unwrap();
        write(&t, "keep.txt", "k");

        let pick = vec!["a.txt".to_string(), "added.txt".to_string()];
        save(t.path(), "", Some(&pick)).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("a\n"));
        assert_eq!(read(&t, "added.txt"), None);
        assert_eq!(read(&t, "keep.txt").as_deref(), Some("k"));
        let st = crate::git::status::working_status(&t.repo).unwrap();
        assert!(st.staged.is_empty(), "{st:?}");
        assert_eq!(st.unstaged.len(), 1, "only keep.txt left: {st:?}");

        let e = list(&mut t.repo).unwrap().remove(0);
        assert!(e.message.starts_with(&short_oid(&t.repo.head().unwrap().target().unwrap())));
        apply(t.path(), 0, &e.oid, true, false).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("a3\n"));
        assert_eq!(read(&t, "added.txt").as_deref(), Some("x"));
        let mut idx = t.repo.index().unwrap();
        idx.read(true).unwrap(); // this handle cached the index before the pop
        let staged_a = idx.get_path(std::path::Path::new("a.txt"), 0).unwrap();
        assert_eq!(t.repo.find_blob(staged_a.id).unwrap().content(), b"a2\n");
        assert!(idx.get_path(std::path::Path::new("added.txt"), 0).is_some());
    }

    #[test]
    fn partial_stash_takes_both_sides_of_a_staged_rename() {
        let mut t = TestRepo::new();
        t.commit_file("old.txt", "same content\n", "init");
        std::fs::rename(t.path().join("old.txt"), t.path().join("new.txt")).unwrap();
        crate::git::status::stage(&t.repo, "old.txt").unwrap();
        crate::git::status::stage(&t.repo, "new.txt").unwrap();
        write(&t, "keep.txt", "k");

        save(t.path(), "", Some(&["new.txt".to_string()])).unwrap();
        assert_eq!(read(&t, "old.txt").as_deref(), Some("same content\n"));
        assert_eq!(read(&t, "new.txt"), None);
        assert_eq!(read(&t, "keep.txt").as_deref(), Some("k"));
        let st = crate::git::status::working_status(&t.repo).unwrap();
        assert!(st.staged.is_empty(), "{st:?}");
        assert_eq!(list(&mut t.repo).unwrap().len(), 1);
    }

    #[test]
    fn message_prefixes() {
        assert_eq!(split_message("On main: hi"), (Some("main".into()), "hi".into()));
        assert_eq!(
            split_message("WIP on feat/x: abc1234 subj"),
            (Some("feat/x".into()), "abc1234 subj".into())
        );
        assert_eq!(split_message("odd"), (None, "odd".into()));
    }
}

