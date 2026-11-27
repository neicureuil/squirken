//! Cherry-pick, revert (applied in memory, so a conflict changes nothing) and reset of HEAD.

use git2::{Commit, Oid, Repository, ResetType};

use super::repo::{Identity, advance_head, ensure_idle, signature};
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

/// Apply `rev`'s change on top of HEAD as a new commit, keeping its author.
pub fn cherry_pick(repo: &Repository, rev: &str, identity: &Identity) -> Result<()> {
    let commit = repo.find_commit(Oid::from_str(rev)?)?;
    let head = head_commit(repo)?;
    let mut index = repo.cherrypick_commit(&commit, &head, mainline(&commit), None)?;
    if index.has_conflicts() {
        return Err(GitError::Message(format!(
            "cherry-picking {} conflicts with HEAD — nothing changed",
            short_oid(&commit.id())
        )));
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
    advance_head(repo, oid, &format!("cherry-pick: {summary}"))
}

/// Commit the inverse of `rev`'s change on top of HEAD.
pub fn revert(repo: &Repository, rev: &str, identity: &Identity) -> Result<()> {
    let commit = repo.find_commit(Oid::from_str(rev)?)?;
    let head = head_commit(repo)?;
    let mut index = repo.revert_commit(&commit, &head, mainline(&commit), None)?;
    if index.has_conflicts() {
        return Err(GitError::Message(format!(
            "reverting {} conflicts with later changes — nothing changed",
            short_oid(&commit.id())
        )));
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
    advance_head(repo, oid, &format!("revert: Revert \"{summary}\""))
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
        t.repo.set_head("refs/heads/main-line").unwrap();
        t.repo
            .checkout_head(Some(git2::build::CheckoutBuilder::new().force()))
            .unwrap();
        assert_eq!(read(&t, "f.txt"), None);

        cherry_pick(&t.repo, &feature.to_string(), &identity()).unwrap();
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
        let err = cherry_pick(&t.repo, &c.to_string(), &identity()).unwrap_err();
        assert!(err.to_string().contains("already applied"));
    }

    #[test]
    fn revert_undoes_change() {
        let t = TestRepo::new();
        t.commit_file("a.txt", "1", "base");
        let two = t.commit_file("a.txt", "2", "two");
        t.commit_file("b.txt", "b", "add b");
        revert(&t.repo, &two.to_string(), &identity()).unwrap();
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
        assert!(revert(&t.repo, &two.to_string(), &identity()).is_err());
        assert_eq!(t.repo.head().unwrap().target().unwrap(), three);
        assert_eq!(read(&t, "a.txt").as_deref(), Some("3"));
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
