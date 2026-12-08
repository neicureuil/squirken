//! Cherry-pick, revert (applied in memory: a conflict changes nothing unless asked to stop on it) and reset of HEAD.

use git2::{CherrypickOptions, Commit, Oid, Repository, ResetType, RevertOptions};

use super::merge::{self, Applied};
use super::repo::{Identity, advance_head, ensure_idle, has_tracked_changes, signature};
use super::{GitError, Result, short_oid};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ResetMode {
    /// Keep the index and working tree (changes end up staged).
    Soft,
    /// Reset the index, keep working-tree files (changes end up unstaged).
    Mixed,
    /// Overwrite the index and working tree.
    Hard,
}

impl ResetMode {
    pub fn label(self) -> &'static str {
        match self {
            ResetMode::Soft => "soft",
            ResetMode::Mixed => "mixed",
            ResetMode::Hard => "hard",
        }
    }
}

/// Apply `rev`'s change on top of HEAD as a new commit, keeping its author; conflicts as for `merge::merge`.
pub fn cherry_pick(repo: &Repository, rev: &str, identity: &Identity, stop: bool) -> Result<Applied> {
    let commit = repo.find_commit(Oid::from_str(rev)?)?;
    let head = head_commit(repo)?;
    let mut index = repo.cherrypick_commit(&commit, &head, mainline(&commit), None)?;
    if index.has_conflicts() {
        if has_tracked_changes(repo)? {
            return Err(GitError::Message(format!(
                "cherry-picking {} conflicts with HEAD — commit or stash your changes to resolve it",
                short_oid(&commit.id())
            )));
        }
        if !stop {
            return Ok(Applied::WouldConflict(merge::conflict_count(&index)?));
        }
        let mut opts = CherrypickOptions::new();
        opts.mainline(mainline(&commit)).checkout_builder(merge::conflict_checkout());
        repo.cherrypick(&commit, Some(&mut opts))?;
        return merge::stopped(repo);
    }
    let tree = repo.find_tree(index.write_tree_to(repo)?)?;
    if tree.id() == head.tree_id() {
        return Err(GitError::Message(format!(
            "{} is already applied — nothing to cherry-pick",
            short_oid(&commit.id())
        )));
    }
    let committer = signature(repo, identity)?;
    let message = String::from_utf8_lossy(commit.message_bytes()).into_owned();
    let oid = repo.commit(None, &commit.author(), &committer, &message, &tree, &[&head])?;
    let summary = commit.summary().ok().flatten().unwrap_or("");
    advance_head(repo, oid, &format!("cherry-pick: {summary}"))?;
    Ok(Applied::Done)
}

/// Commit the inverse of `rev`'s change on top of HEAD; conflicts as for `merge::merge`.
pub fn revert(repo: &Repository, rev: &str, identity: &Identity, stop: bool) -> Result<Applied> {
    let commit = repo.find_commit(Oid::from_str(rev)?)?;
    let head = head_commit(repo)?;
    let mut index = repo.revert_commit(&commit, &head, mainline(&commit), None)?;
    if index.has_conflicts() {
        if has_tracked_changes(repo)? {
            return Err(GitError::Message(format!(
                "reverting {} conflicts with later changes — commit or stash your changes to resolve it",
                short_oid(&commit.id())
            )));
        }
        if !stop {
            return Ok(Applied::WouldConflict(merge::conflict_count(&index)?));
        }
        let mut opts = RevertOptions::new();
        opts.mainline(mainline(&commit)).checkout_builder(merge::conflict_checkout());
        repo.revert(&commit, Some(&mut opts))?;
        return merge::stopped(repo);
    }
    let tree = repo.find_tree(index.write_tree_to(repo)?)?;
    if tree.id() == head.tree_id() {
        return Err(GitError::Message(format!(
            "reverting {} changes nothing",
            short_oid(&commit.id())
        )));
    }
    let sig = signature(repo, identity)?;
    let summary = commit.summary().ok().flatten().unwrap_or("");
    let message = format!("Revert \"{summary}\"\n\nThis reverts commit {}.\n", commit.id());
    let oid = repo.commit(None, &sig, &sig, &message, &tree, &[&head])?;
    advance_head(repo, oid, &format!("revert: Revert \"{summary}\""))?;
    Ok(Applied::Done)
}

/// Move HEAD (or its branch) to `rev`, keeping the old tip in `ORIG_HEAD`.
pub fn reset(repo: &Repository, rev: &str, mode: ResetMode) -> Result<()> {
    let old = head_commit(repo)?.id();
    let target = repo.find_commit(Oid::from_str(rev)?)?;
    let kind = match mode {
        ResetMode::Soft => ResetType::Soft,
        ResetMode::Mixed => ResetType::Mixed,
        ResetMode::Hard => ResetType::Hard,
    };
    repo.reset(target.as_object(), kind, None)?;
    repo.reference("ORIG_HEAD", old, true, "reset: previous tip")?;
    Ok(())
}

fn head_commit(repo: &Repository) -> Result<Commit<'_>> {
    ensure_idle(repo)?;
    let head = repo
        .head()
        .map_err(|_| GitError::Message("HEAD has no commit yet".into()))?;
    Ok(head.peel_to_commit()?)
}

/// A merge commit is applied relative to its first parent (`-m 1`).
fn mainline(commit: &Commit) -> u32 {
    if commit.parent_count() > 1 { 1 } else { 0 }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    fn identity() -> Identity {
        Identity {
            name: "Picker".into(),
            email: "picker@example.com".into(),
        }
    }

    fn head_summary(t: &TestRepo) -> String {
        let c = t.repo.head().unwrap().peel_to_commit().unwrap();
        c.summary().unwrap().unwrap().to_string()
    }

    fn read(t: &TestRepo, rel: &str) -> Option<String> {
        std::fs::read_to_string(t.path().join(rel)).ok()
    }

    #[test]
    fn cherry_pick_from_other_branch() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "base", "base");
        t.branch("main-line");
        let feature = t.commit_file("f.txt", "feature", "add f");
        // Back to the base on a separate branch.
        t.checkout("main-line");
        assert_eq!(read(&t, "f.txt"), None);

        assert_eq!(cherry_pick(&t.repo, &feature.to_string(), &identity(), false).unwrap(), Applied::Done);
        assert_eq!(head_summary(&t), "add f");
        assert_eq!(read(&t, "f.txt").as_deref(), Some("feature"));
        let head = t.repo.head().unwrap();
        assert_eq!(head.shorthand().unwrap(), "main-line");
        let c = head.peel_to_commit().unwrap();
        assert_eq!(c.author().name().unwrap(), "Test User");
        assert_eq!(c.committer().name().unwrap(), "Picker");
    }

    #[test]
    fn cherry_pick_already_applied_is_refused() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "base");
        let c = t.commit_file("a.txt", "2", "two");
        let err = cherry_pick(&t.repo, &c.to_string(), &identity(), false).unwrap_err();
        assert!(err.to_string().contains("already applied"));
    }

    #[test]
    fn revert_undoes_change() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "base");
        let two = t.commit_file("a.txt", "2", "two");
        t.commit_file("b.txt", "b", "add b");
        revert(&t.repo, &two.to_string(), &identity(), false).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("1"));
        assert_eq!(read(&t, "b.txt").as_deref(), Some("b"));
        assert_eq!(head_summary(&t), "Revert \"two\"");
    }

    #[test]
    fn revert_conflict_changes_nothing() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "base");
        let two = t.commit_file("a.txt", "2", "two");
        let three = t.commit_file("a.txt", "3", "three");
        assert_eq!(revert(&t.repo, &two.to_string(), &identity(), false).unwrap(), Applied::WouldConflict(1));
        assert_eq!(t.repo.head().unwrap().target().unwrap(), three);
        assert_eq!(read(&t, "a.txt").as_deref(), Some("3"));
        assert_eq!(t.repo.state(), git2::RepositoryState::Clean);
    }

    #[test]
    fn revert_stops_on_conflicts_then_concludes() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "base");
        let two = t.commit_file("a.txt", "2", "two");
        t.commit_file("a.txt", "3", "three");
        assert_eq!(revert(&t.repo, &two.to_string(), &identity(), true).unwrap(), Applied::Stopped(1));
        let ongoing = merge::ongoing(&t.repo).unwrap().unwrap();
        assert_eq!(ongoing.op, merge::Operation::Revert);
        assert_eq!(ongoing.conflicts, ["a.txt"]);
        assert!(ongoing.message.starts_with("Revert \"two\""));

        merge::resolve_file(&t.repo, "a.txt", merge::Pick::Theirs).unwrap();
        merge::conclude(&t.repo, &ongoing.message, &identity()).unwrap();
        assert_eq!(head_summary(&t), "Revert \"two\"");
        assert_eq!(read(&t, "a.txt").as_deref(), Some("1"));
        assert_eq!(t.repo.state(), git2::RepositoryState::Clean);
    }

    #[test]
    fn cherry_pick_stops_on_conflicts_then_aborts() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "base", "base");
        t.branch("side");
        let theirs = t.commit_file("a.txt", "theirs", "theirs");
        t.checkout("side");
        let ours = t.commit_file("a.txt", "ours", "ours");
        assert_eq!(cherry_pick(&t.repo, &theirs.to_string(), &identity(), true).unwrap(), Applied::Stopped(1));
        assert_eq!(merge::ongoing(&t.repo).unwrap().unwrap().op, merge::Operation::CherryPick);
        assert!(read(&t, "a.txt").unwrap().contains("<<<<<<<"));

        merge::abort(t.path()).unwrap();
        assert_eq!(t.repo.state(), git2::RepositoryState::Clean);
        assert_eq!(t.repo.head().unwrap().target().unwrap(), ours);
        assert_eq!(read(&t, "a.txt").as_deref(), Some("ours"));
    }

    #[test]
    fn a_git_sequence_only_shows_its_conflicts() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "base", "base");
        t.branch("side");
        let theirs = t.commit_file("a.txt", "theirs", "theirs");
        t.checkout("side");
        t.commit_file("a.txt", "ours", "ours");
        cherry_pick(&t.repo, &theirs.to_string(), &identity(), true).unwrap();
        // As `git cherry-pick A..B` leaves it: a todo list in `sequencer/`.
        std::fs::create_dir_all(t.repo.path().join("sequencer")).unwrap();
        std::fs::write(t.repo.path().join("sequencer/todo"), "pick 0000000 next\n").unwrap();
        assert_eq!(t.repo.state(), git2::RepositoryState::CherryPickSequence);
        let ongoing = merge::ongoing(&t.repo).unwrap().unwrap();
        assert_eq!(ongoing.op, merge::Operation::Conflicts);
        assert!(!ongoing.op.concludes());
    }

    #[test]
    fn a_resolved_cherry_pick_keeps_its_author() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "base", "base");
        t.branch("side");
        let theirs = t.commit_file("a.txt", "theirs", "theirs");
        t.checkout("side");
        t.commit_file("a.txt", "ours", "ours");
        cherry_pick(&t.repo, &theirs.to_string(), &identity(), true).unwrap();
        merge::resolve_file(&t.repo, "a.txt", merge::Pick::Theirs).unwrap();
        merge::conclude(&t.repo, "theirs", &identity()).unwrap();
        let c = t.repo.head().unwrap().peel_to_commit().unwrap();
        assert_eq!(c.author().name().unwrap(), "Test User");
        assert_eq!(c.committer().name().unwrap(), "Picker");
        assert_eq!(read(&t, "a.txt").as_deref(), Some("theirs"));
    }

    #[test]
    fn reset_modes() {
        let t = TestRepo::new();
        let base = t.commit_file("a.txt", "1", "base");
        let two = t.commit_file("a.txt", "2", "two");

        reset(&t.repo, &base.to_string(), ResetMode::Soft).unwrap();
        assert_eq!(t.repo.head().unwrap().target().unwrap(), base);
        assert_eq!(read(&t, "a.txt").as_deref(), Some("2"));
        assert_eq!(t.repo.refname_to_id("ORIG_HEAD").unwrap(), two);
        // Soft keeps the change staged.
        let staged = t.repo.statuses(None).unwrap();
        assert!(staged.iter().any(|s| s.status().is_index_modified()));

        reset(&t.repo, &two.to_string(), ResetMode::Soft).unwrap();
        reset(&t.repo, &base.to_string(), ResetMode::Hard).unwrap();
        assert_eq!(read(&t, "a.txt").as_deref(), Some("1"));
        assert!(t.repo.statuses(None).unwrap().is_empty());
    }
}
