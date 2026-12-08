//! Interactive rebase of the checked-out branch onto any commit: one of its
//! ancestors (rewrite the branch in place) or another branch's tip (replay the
//! branch's own commits, from the merge base, on top of it).
//!
//! libgit2's own rebase API only replays commits as-is, so this module runs the
//! todo list itself: each step is cherry-picked *in memory* onto the commit
//! built so far (`Repository::cherrypick_commit` → index → tree → commit), so
//! nothing on disk or in refs changes until every step has applied. A conflict
//! anywhere aborts cleanly with the branch untouched — mirroring the
//! fast-forward-only pull, there is no conflict resolution UI (yet). Once all
//! steps succeed, the working tree is checked out to the new tip, the branch
//! is moved there, and `ORIG_HEAD` keeps the old tip for recovery.
//!
//! Supported actions: pick, reword (new subject line), squash, fixup, drop,
//! plus reordering. Like plain `git rebase -i` (no `--rebase-merges`), merge
//! commits in range are left out and the commits they brought in are replayed
//! in topological order — the history comes out linear. Like `git rebase`,
//! commits whose change is already in the base (same patch id) are left out.
//! Not supported: edit / exec stops, preserving merges.

use std::collections::HashSet;
use std::path::Path;

use git2::{Oid, Repository, Sort, StatusOptions};

use super::repo::Identity;
use super::stash::{self, AutoStashOutcome};
use super::{GitError, Result};

/// What to do with one commit of the todo list.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum RebaseAction {
    Pick,
    /// Keep the changes, replace the subject line (the body is kept).
    Reword(String),
    /// Meld into the previous commit, concatenating both messages.
    Squash,
    /// Meld into the previous commit, keeping only its message.
    Fixup,
    Drop,
}

impl RebaseAction {
    /// Squash and fixup fold into the commit before them.
    pub fn melds(&self) -> bool {
        matches!(self, RebaseAction::Squash | RebaseAction::Fixup)
    }
}

/// One commit of the todo list, as planned (oldest first, like `git rebase -i`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RebaseStep {
    pub oid: String,
    pub short_oid: String,
    pub summary: String,
    pub author: String,
    pub action: RebaseAction,
}

/// A rebase of `branch` (currently at `tip`) onto `base`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RebasePlan {
    pub branch: String,
    pub base: String,
    pub base_short: String,
    pub tip: String,
    pub steps: Vec<RebaseStep>,
    /// Merge commits in range that are left out (their side's commits are
    /// replayed as steps), so the result is linear.
    pub flattened_merges: usize,
    /// Commits left out because the base already has the same change.
    pub already_upstream: usize,
}

impl RebasePlan {
    /// Why this todo list can't run as-is, if it can't.
    pub fn problem(&self) -> Option<String> {
        let first_kept = self.steps.iter().find(|s| s.action != RebaseAction::Drop);
        if let Some(step) = first_kept
            && step.action.melds()
        {
            return Some(format!(
                "{} can't be squashed: there's no earlier commit to meld it into",
                step.short_oid
            ));
        }
        self.steps.iter().find_map(|s| match &s.action {
            RebaseAction::Reword(subject) if subject.trim().is_empty() => {
                Some(format!("{} needs a commit message", s.short_oid))
            }
            _ => None,
        })
    }

    /// Commits the branch will have above the base once the plan runs (before
    /// any that turn out empty are skipped).
    pub fn resulting_commits(&self) -> usize {
        self.steps
            .iter()
            .filter(|s| !matches!(s.action, RebaseAction::Drop) && !s.action.melds())
            .count()
    }
}

/// What a finished rebase did.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RebaseOutcome {
    pub branch: String,
    /// Commits on the branch above the base afterwards.
    pub commits: usize,
    /// Picks that applied as no change at all and were left out.
    pub skipped_empty: usize,
    pub new_tip: String,
    /// What happened to the local changes, when they were auto-stashed.
    pub stash: Option<AutoStashOutcome>,
}

/// Plan rebasing the checked-out branch onto `base` (a commit hex oid): every
/// commit of the branch not in `base` (from their merge base up to HEAD),
/// oldest first, all set to pick.
pub fn plan(repo: &Repository, base: &str) -> Result<RebasePlan> {
    let head = repo.head()?;
    if repo.head_detached().unwrap_or(false) || !head.is_branch() {
        return Err(GitError::Message(
            "check out a branch first — interactive rebase rewrites the current branch".into(),
        ));
    }
    let branch = head
        .shorthand()
        .map_err(|_| GitError::Message("invalid branch name".into()))?
        .to_string();
    let tip = head
        .target()
        .ok_or_else(|| GitError::Message("the branch has no commits".into()))?;
    let base_oid = Oid::from_str(base)?;
    if base_oid == tip {
        return Err(GitError::Message(
            "pick an older commit: nothing comes after the branch tip".into(),
        ));
    }
    if repo.graph_descendant_of(base_oid, tip)? {
        return Err(GitError::Message(format!(
            "'{branch}' has no commits of its own past that commit — merge it to fast-forward"
        )));
    }
    repo.merge_base(base_oid, tip)
        .map_err(|_| GitError::Message(format!("'{branch}' and that commit share no history")))?;
    let upstream = upstream_patch_ids(repo, base_oid, tip)?;

    let mut walk = repo.revwalk()?;
    walk.push(tip)?;
    walk.hide(base_oid)?;
    walk.set_sorting(Sort::TOPOLOGICAL | Sort::REVERSE)?;
    let mut steps = Vec::new();
    let mut flattened_merges = 0;
    let mut already_upstream = 0;
    for oid in walk {
        let commit = repo.find_commit(oid?)?;
        if commit.parent_count() > 1 {
            flattened_merges += 1;
            continue;
        }
        if !upstream.is_empty() && upstream.contains(&patch_id(repo, &commit)?) {
            already_upstream += 1;
            continue;
        }
        steps.push(RebaseStep {
            oid: commit.id().to_string(),
            short_oid: super::short_oid(&commit.id()),
            summary: commit.summary().ok().flatten().unwrap_or("").to_string(),
            author: commit.author().name().unwrap_or("").to_string(),
            action: RebaseAction::Pick,
        });
    }
    if steps.is_empty() {
        let why = if already_upstream > 0 {
            "nothing to rebase: that commit already has every change of the branch"
        } else {
            "nothing to rebase: the branch only has merge commits past that commit"
        };
        return Err(GitError::Message(why.into()));
    }

    Ok(RebasePlan {
        branch,
        base: base_oid.to_string(),
        base_short: super::short_oid(&base_oid),
        tip: tip.to_string(),
        steps,
        flattened_merges,
        already_upstream,
    })
}

/// Patch ids of the base's own commits (those the branch doesn't have).
fn upstream_patch_ids(repo: &Repository, base: Oid, tip: Oid) -> Result<HashSet<Oid>> {
    let mut walk = repo.revwalk()?;
    walk.push(base)?;
    walk.hide(tip)?;
    let mut ids = HashSet::new();
    for oid in walk {
        let commit = repo.find_commit(oid?)?;
        if commit.parent_count() == 1 {
            ids.insert(patch_id(repo, &commit)?);
        }
    }
    Ok(ids)
}

/// The change a single-parent commit makes, independent of where it sits.
fn patch_id(repo: &Repository, commit: &git2::Commit) -> Result<Oid> {
    let parent = commit.parent(0)?.tree()?;
    // Without binary content, two different edits of one binary file would share a patch id.
    let mut opts = git2::DiffOptions::new();
    opts.show_binary(true);
    let diff = repo.diff_tree_to_tree(Some(&parent), Some(&commit.tree()?), Some(&mut opts))?;
    Ok(diff.patchid(None)?)
}

/// Run `plan` against the repository at `repo_path`. Fails without changing
/// anything if the tree is dirty (unless `autostash` sets the changes aside
/// meanwhile), the branch moved since planning, or a step conflicts.
pub fn run(repo_path: &Path, plan: &RebasePlan, identity: &Identity, autostash: bool) -> Result<RebaseOutcome> {
    if let Some(problem) = plan.problem() {
        return Err(GitError::Message(problem));
    }
    let mut repo = super::repo::open(repo_path)?;
    preflight(&repo, plan, !autostash)?;

    let committer = super::repo::signature(&repo, identity)?;

    let mut tip = repo.find_commit(Oid::from_str(&plan.base)?)?;
    let mut built = 0usize; // commits created on top of the base so far
    let mut skipped_empty = 0usize;

    for step in &plan.steps {
        if step.action == RebaseAction::Drop {
            continue;
        }
        let commit = repo.find_commit(Oid::from_str(&step.oid)?)?;
        let mut index = repo.cherrypick_commit(&commit, &tip, 0, None)?;
        if index.has_conflicts() {
            return Err(GitError::Message(format!(
                "{} “{}” conflicts with the commits before it — rebase cancelled, nothing changed",
                step.short_oid, step.summary
            )));
        }
        let tree = repo.find_tree(index.write_tree_to(&repo)?)?;
        let message = String::from_utf8_lossy(commit.message_bytes()).into_owned();

        // With nothing built yet (earlier picks all empty) `tip` is the base: meld would rewrite it.
        if step.action.melds() && built > 0 {
            // Replace the tip with a commit holding both changes.
            let base_message = String::from_utf8_lossy(tip.message_bytes()).into_owned();
            let merged = match step.action {
                RebaseAction::Squash => {
                    format!("{}\n\n{}", base_message.trim_end(), message.trim_end())
                }
                _ => base_message,
            };
            let parents: Vec<git2::Commit> = tip.parents().collect();
            let parent_refs: Vec<&git2::Commit> = parents.iter().collect();
            let oid = repo.commit(None, &tip.author(), &committer, &merged, &tree, &parent_refs)?;
            tip = repo.find_commit(oid)?;
            continue;
        }

        // A pick that changes nothing on top of what's built is left out.
        if tree.id() == tip.tree_id() {
            skipped_empty += 1;
            continue;
        }
        let message = match &step.action {
            RebaseAction::Reword(subject) => reword(&message, subject),
            _ => message,
        };
        let oid = repo.commit(None, &commit.author(), &committer, &message, &tree, &[&tip])?;
        tip = repo.find_commit(oid)?;
        built += 1;
    }

    // Everything applied: move the working tree, then the branch.
    let new_tip = tip.id();
    drop(tip); // releases its borrow of `repo`, which the auto-stash needs mutably
    let stash = if autostash {
        Some(stash::around(&mut repo, |repo| finish(repo, plan, new_tip))?)
    } else {
        finish(&repo, plan, new_tip)?;
        None
    };

    Ok(RebaseOutcome {
        branch: plan.branch.clone(),
        commits: built,
        skipped_empty,
        new_tip: super::short_oid(&new_tip),
        stash,
    })
}

/// Check out the rebased tip, move the branch there and keep the old tip in `ORIG_HEAD`.
fn finish(repo: &Repository, plan: &RebasePlan, tip: Oid) -> Result<()> {
    let old_tip = Oid::from_str(&plan.tip)?;
    let mut checkout = git2::build::CheckoutBuilder::new();
    checkout.safe();
    repo.checkout_tree(repo.find_commit(tip)?.as_object(), Some(&mut checkout))?;
    let refname = format!("refs/heads/{}", plan.branch);
    repo.find_reference(&refname)?.set_target(
        tip,
        &format!("rebase -i (finish): {} onto {}", plan.branch, plan.base_short),
    )?;
    repo.reference("ORIG_HEAD", old_tip, true, "rebase -i: previous tip")?;
    Ok(())
}

/// The repo must be idle, on the planned branch at the planned tip, and with
/// `clean`, have no tracked changes (untracked files are fine — the safe checkout guards them).
fn preflight(repo: &Repository, plan: &RebasePlan, clean: bool) -> Result<()> {
    super::repo::ensure_idle(repo)?;
    let head = repo.head()?;
    let on_branch = head.shorthand().ok() == Some(plan.branch.as_str());
    if !on_branch || head.target().map(|o| o.to_string()) != Some(plan.tip.clone()) {
        return Err(GitError::Message(format!(
            "'{}' changed since the rebase was planned — start it again",
            plan.branch
        )));
    }
    if !clean {
        return Ok(());
    }
    let mut opts = StatusOptions::new();
    opts.include_untracked(false).include_ignored(false);
    if !repo.statuses(Some(&mut opts))?.is_empty() {
        return Err(GitError::Message(
            "commit or stash your changes before rebasing".into(),
        ));
    }
    Ok(())
}

/// Replace a message's subject line, keeping its body.
fn reword(message: &str, subject: &str) -> String {
    match message.split_once('\n') {
        Some((_, body)) if !body.trim().is_empty() => {
            format!("{}\n{}", subject.trim(), body.trim_end())
        }
        _ => subject.trim().to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::git::testutil::TestRepo;

    fn identity() -> Identity {
        Identity {
            name: "Rebaser".into(),
            email: "rebaser@example.com".into(),
        }
    }

    /// base → a → b → c, each touching its own file.
    fn linear() -> (TestRepo, Oid) {
        let t = TestRepo::new();
        let base = t.commit_file("base.txt", "base", "base");
        t.commit_file("a.txt", "a", "add a");
        t.commit_file("b.txt", "b", "add b\n\nwhy b");
        t.commit_file("c.txt", "c", "add c");
        (t, base)
    }

    fn subjects(t: &TestRepo) -> Vec<String> {
        let mut walk = t.repo.revwalk().unwrap();
        walk.push_head().unwrap();
        walk.set_sorting(Sort::TOPOLOGICAL | Sort::REVERSE).unwrap();
        walk.map(|o| {
            let c = t.repo.find_commit(o.unwrap()).unwrap();
            c.summary().unwrap().unwrap().to_string()
        })
        .collect()
    }

    fn head_message(t: &TestRepo) -> String {
        let c = t.repo.head().unwrap().peel_to_commit().unwrap();
        c.message().unwrap().to_string()
    }

    #[test]
    fn plan_lists_commits_oldest_first() {
        let (t, base) = linear();
        let p = plan(&t.repo, &base.to_string()).unwrap();
        let names: Vec<_> = p.steps.iter().map(|s| s.summary.as_str()).collect();
        assert_eq!(names, ["add a", "add b", "add c"]);
        assert!(p.steps.iter().all(|s| s.action == RebaseAction::Pick));
        assert_eq!(p.resulting_commits(), 3);
    }

    #[test]
    fn plan_rejects_the_tip() {
        let (t, _) = linear();
        let tip = t.repo.head().unwrap().target().unwrap().to_string();
        assert!(plan(&t.repo, &tip).is_err());
    }

    /// base → m1 on main; base → f1 → f2 on feature (checked out). Returns (repo, base, m1).
    fn diverged() -> (TestRepo, Oid, Oid) {
        let t = TestRepo::new();
        let base = t.commit_file("base.txt", "base", "base");
        t.branch("feature");
        let m1 = t.commit_file("m.txt", "m", "add m");
        t.checkout("feature");
        t.commit_file("f1.txt", "f1", "add f1");
        t.commit_file("f2.txt", "f2", "add f2");
        (t, base, m1)
    }

    #[test]
    fn rebase_onto_a_newer_branch() {
        let (t, _, m1) = diverged();
        let p = plan(&t.repo, &m1.to_string()).unwrap();
        let names: Vec<_> = p.steps.iter().map(|s| s.summary.as_str()).collect();
        assert_eq!(names, ["add f1", "add f2"]);
        run(t.path(), &p, &identity(), false).unwrap();
        assert_eq!(subjects(&t), ["base", "add m", "add f1", "add f2"]);
        assert!(t.path().join("m.txt").exists());
        assert_eq!(t.repo.head().unwrap().shorthand().unwrap(), "feature");
    }

    #[test]
    fn commits_already_upstream_are_left_out() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "base", "base");
        t.branch("feature");
        t.commit_file("f1.txt", "f1", "add f1 (picked)");
        let m2 = t.commit_file("m.txt", "m", "add m");
        t.checkout("feature");
        t.commit_file("f1.txt", "f1", "add f1");
        t.commit_file("f2.txt", "f2", "add f2");
        let p = plan(&t.repo, &m2.to_string()).unwrap();
        assert_eq!(p.already_upstream, 1);
        let names: Vec<_> = p.steps.iter().map(|s| s.summary.as_str()).collect();
        assert_eq!(names, ["add f2"]);
        run(t.path(), &p, &identity(), false).unwrap();
        assert_eq!(subjects(&t), ["base", "add f1 (picked)", "add m", "add f2"]);
    }

    #[test]
    fn different_edits_of_a_binary_file_are_not_upstream() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "base", "base");
        t.branch("feature");
        let m1 = t.commit_file("img.bin", "\0main", "binary on main");
        t.checkout("feature");
        t.commit_file("img.bin", "\0feature", "binary on feature");
        let p = plan(&t.repo, &m1.to_string()).unwrap();
        assert_eq!(p.already_upstream, 0);
        assert_eq!(p.steps.len(), 1);
    }

    #[test]
    fn unrelated_histories_are_refused() {
        let (t, _, _) = diverged();
        let sig = git2::Signature::now("Test User", "test@example.com").unwrap();
        let tree = t.repo.find_tree(t.repo.treebuilder(None).unwrap().write().unwrap()).unwrap();
        let orphan = t.repo.commit(None, &sig, &sig, "orphan", &tree, &[]).unwrap();
        let err = plan(&t.repo, &orphan.to_string()).unwrap_err();
        assert!(err.to_string().contains("share no history"));
    }

    #[test]
    fn branch_behind_the_base_is_refused() {
        let (t, base, m1) = diverged();
        // main (at m1) is ahead of a branch sitting on base.
        t.repo.branch("behind", &t.repo.find_commit(base).unwrap(), false).unwrap();
        t.checkout("behind");
        let err = plan(&t.repo, &m1.to_string()).unwrap_err();
        assert!(err.to_string().contains("no commits of its own"));
    }

    #[test]
    fn reorder_drop_and_reword() {
        let (t, base) = linear();
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        // c, then b reworded; a dropped.
        p.steps.swap(0, 2);
        p.steps[1].action = RebaseAction::Reword("better b".into());
        p.steps[2].action = RebaseAction::Drop;
        let out = run(t.path(), &p, &identity(), false).unwrap();
        assert_eq!(out.commits, 2);
        assert_eq!(subjects(&t), ["base", "add c", "better b"]);
        // The body survives the reword; the dropped file is gone from disk.
        assert_eq!(head_message(&t), "better b\n\nwhy b");
        assert!(!t.path().join("a.txt").exists());
        assert!(t.path().join("c.txt").exists());
        // ORIG_HEAD points at the old tip.
        let orig = t.repo.find_reference("ORIG_HEAD").unwrap().target().unwrap();
        assert_eq!(orig.to_string(), p.tip);
    }

    #[test]
    fn squash_and_fixup_meld_into_previous() {
        let (t, base) = linear();
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        p.steps[1].action = RebaseAction::Squash;
        p.steps[2].action = RebaseAction::Fixup;
        assert_eq!(p.resulting_commits(), 1);
        let out = run(t.path(), &p, &identity(), false).unwrap();
        assert_eq!(out.commits, 1);
        assert_eq!(subjects(&t), ["base", "add a"]);
        // Squash appends b's message; fixup discards c's.
        assert_eq!(head_message(&t).trim_end(), "add a\n\nadd b\n\nwhy b");
        let tree = t.repo.head().unwrap().peel_to_tree().unwrap();
        for f in ["a.txt", "b.txt", "c.txt"] {
            assert!(tree.get_name(f).is_some(), "{f} missing");
        }
    }

    #[test]
    fn fixup_after_only_empty_picks_never_rewrites_the_base() {
        let t = TestRepo::new();
        let base = t.commit_file("f.txt", "1\n", "base");
        t.commit_file("f.txt", "2\n", "to two");
        t.commit_file("f.txt", "1\n", "back to one");
        t.commit_file("g.txt", "g", "add g");
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        // Without "to two", "back to one" changes nothing on the base: skipped as empty.
        p.steps[0].action = RebaseAction::Drop;
        p.steps[2].action = RebaseAction::Fixup;
        let out = run(t.path(), &p, &identity(), false).unwrap();
        assert_eq!(out.skipped_empty, 1);
        assert_eq!(subjects(&t), ["base", "add g"]);
        let head = t.repo.head().unwrap().peel_to_commit().unwrap();
        assert_eq!(head.parent_id(0).unwrap(), base, "the base commit is untouched");
    }

    #[test]
    fn leading_squash_is_rejected() {
        let (t, base) = linear();
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        p.steps[0].action = RebaseAction::Drop;
        p.steps[1].action = RebaseAction::Fixup;
        assert!(p.problem().is_some());
        assert!(run(t.path(), &p, &identity(), false).is_err());
    }

    #[test]
    fn conflict_aborts_and_leaves_branch_untouched() {
        let t = TestRepo::new();
        let base = t.commit_file("f.txt", "one\n", "base");
        t.commit_file("f.txt", "two\n", "to two");
        t.commit_file("f.txt", "three\n", "to three");
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        // Applying "to three" straight onto base conflicts (base has "one").
        p.steps[0].action = RebaseAction::Drop;
        let before = t.repo.head().unwrap().target().unwrap();
        let err = run(t.path(), &p, &identity(), false).unwrap_err();
        assert!(err.to_string().contains("conflicts"));
        assert_eq!(t.repo.head().unwrap().target().unwrap(), before);
        assert_eq!(std::fs::read_to_string(t.path().join("f.txt")).unwrap(), "three\n");
    }

    #[test]
    fn merges_are_flattened_like_plain_rebase_i() {
        // base ── a ── M ── c        (M merges side into main)
        //    └── s ──┘
        let t = TestRepo::new();
        let base = t.commit_file("base.txt", "base", "base");
        let base_commit = t.repo.find_commit(base).unwrap();
        let a = t.commit_file("a.txt", "a", "add a");
        // The side commit is built straight in the object db, off `base`.
        let sig = git2::Signature::now("Test User", "test@example.com").unwrap();
        let mut builder = t.repo.treebuilder(Some(&base_commit.tree().unwrap())).unwrap();
        let blob = t.repo.blob(b"s").unwrap();
        builder.insert("s.txt", blob, 0o100644).unwrap();
        let side_tree = t.repo.find_tree(builder.write().unwrap()).unwrap();
        let s = t.repo.commit(None, &sig, &sig, "add s", &side_tree, &[&base_commit]).unwrap();
        let (a_c, s_c) = (t.repo.find_commit(a).unwrap(), t.repo.find_commit(s).unwrap());
        let mut idx = t.repo.merge_commits(&a_c, &s_c, None).unwrap();
        let merged = t.repo.find_tree(idx.write_tree_to(&t.repo).unwrap()).unwrap();
        t.repo.commit(Some("HEAD"), &sig, &sig, "merge side", &merged, &[&a_c, &s_c]).unwrap();
        t.repo
            .checkout_head(Some(git2::build::CheckoutBuilder::new().force()))
            .unwrap();
        t.commit_file("c.txt", "c", "add c");

        let p = plan(&t.repo, &base.to_string()).unwrap();
        assert_eq!(p.flattened_merges, 1);
        let mut names: Vec<_> = p.steps.iter().map(|s| s.summary.as_str()).collect();
        assert_eq!(names.pop(), Some("add c"));
        names.sort();
        assert_eq!(names, ["add a", "add s"]);

        run(t.path(), &p, &identity(), false).unwrap();
        // Linear now: every commit has one parent, and all changes survive.
        let mut walk = t.repo.revwalk().unwrap();
        walk.push_head().unwrap();
        for oid in walk {
            assert!(t.repo.find_commit(oid.unwrap()).unwrap().parent_count() <= 1);
        }
        for f in ["a.txt", "s.txt", "c.txt"] {
            assert!(t.path().join(f).exists(), "{f} missing");
        }
    }

    #[test]
    fn dirty_tree_is_refused() {
        let (t, base) = linear();
        let p = plan(&t.repo, &base.to_string()).unwrap();
        std::fs::write(t.path().join("a.txt"), "edited").unwrap();
        let err = run(t.path(), &p, &identity(), false).unwrap_err();
        assert!(err.to_string().contains("commit or stash"));
    }

    #[test]
    fn autostash_carries_local_changes_across() {
        let (mut t, base) = linear();
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        p.steps[0].action = RebaseAction::Drop;
        std::fs::write(t.path().join("b.txt"), "edited").unwrap();
        std::fs::write(t.path().join("new.txt"), "untracked").unwrap();
        let out = run(t.path(), &p, &identity(), true).unwrap();
        assert_eq!(out.stash, Some(AutoStashOutcome::Restored));
        assert_eq!(subjects(&t), ["base", "add b", "add c"]);
        assert_eq!(std::fs::read_to_string(t.path().join("b.txt")).unwrap(), "edited");
        assert!(t.path().join("new.txt").exists());
        assert!(stash::list(&mut t.repo).unwrap().is_empty(), "nothing left in the stash");
    }

    #[test]
    fn autostash_keeps_conflicting_changes_stashed() {
        let (mut t, base) = linear();
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        p.steps[0].action = RebaseAction::Drop;
        std::fs::write(t.path().join("a.txt"), "edited").unwrap();
        let out = run(t.path(), &p, &identity(), true).unwrap();
        assert_eq!(out.stash, Some(AutoStashOutcome::SwitchedStashKept));
        assert!(!t.path().join("a.txt").exists(), "a.txt dropped with its commit");
        assert_eq!(stash::list(&mut t.repo).unwrap().len(), 1, "the edit waits in the stash");
    }
}
