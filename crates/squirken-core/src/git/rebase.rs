//! Interactive rebase of the checked-out branch onto any commit: one of its
//! ancestors (rewrite the branch in place) or another branch's tip (replay the
//! branch's own commits, from the merge base, on top of it).
//!
//! libgit2's own rebase API only replays commits as-is, so this module runs the
//! todo list itself: each step is cherry-picked *in memory* onto the commit
//! built so far (`Repository::cherrypick_commit` → index → tree → commit), so
//! nothing on disk or in refs changes until every step has applied. A conflict
//! either changes nothing (reported for the user to choose) or, when asked to
//! stop, is left to resolve the way `git rebase` does: HEAD detached at the
//! commits built so far, the step's markers in the working tree, and a
//! `rebase-merge/` state git reads too (plus our plan, for `resume`). Once all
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
use std::path::{Path, PathBuf};

use git2::{CherrypickOptions, Oid, Repository, ResetType, Signature, Sort, build::CheckoutBuilder};
use serde::{Deserialize, Serialize};

use super::merge::{self, Operation};
use super::repo::{Identity, remove_if_present};
use super::stash::{self, AutoStashOutcome};
use super::{GitError, Result};

/// What to do with one commit of the todo list.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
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

    /// Its word in a git todo list.
    fn verb(&self) -> &'static str {
        match self {
            RebaseAction::Pick => "pick",
            RebaseAction::Reword(_) => "reword",
            RebaseAction::Squash => "squash",
            RebaseAction::Fixup => "fixup",
            RebaseAction::Drop => "drop",
        }
    }
}

/// One commit of the todo list, as planned (oldest first, like `git rebase -i`).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RebaseStep {
    pub oid: String,
    pub short_oid: String,
    pub summary: String,
    pub author: String,
    pub action: RebaseAction,
}

/// A rebase of `branch` (currently at `tip`) onto `base`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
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
    /// Cherry-picks onto the branch (a plan from `pick_plan`), not a rebase of it.
    #[serde(default)]
    pub picks: bool,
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
    /// The commits were cherry-picked onto the branch, not rebased.
    pub picks: bool,
    /// What happened to the local changes, when they were auto-stashed.
    pub stash: Option<AutoStashOutcome>,
}

/// How `run` or `resume` ended.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum RebaseRun {
    Finished(RebaseOutcome),
    /// A step would conflict in this many files: nothing changed (`stop` was off).
    WouldConflict(usize),
    /// Stopped on a step's conflicts in this many files, left to resolve before `resume`.
    Stopped(usize),
}

/// Where the replay stands: the next step to apply and what's built so far.
#[derive(Debug, Clone, Copy)]
struct Progress {
    step: usize,
    tip: Oid,
    /// Commits created on top of the base.
    built: usize,
    skipped_empty: usize,
}

/// What `rebase-merge/squirken.json` keeps for `resume` and `abort`.
#[derive(Serialize, Deserialize)]
struct Saved {
    plan: RebasePlan,
    /// The step stopped on, and what's built before it.
    step: usize,
    tip: String,
    built: usize,
    skipped_empty: usize,
    /// The auto-stash to restore once the rebase ends.
    autostash: Option<String>,
}

impl Saved {
    fn new(plan: &RebasePlan, p: &Progress, autostash: Option<String>) -> Self {
        let tip = p.tip.to_string();
        Saved { plan: plan.clone(), step: p.step, tip, built: p.built, skipped_empty: p.skipped_empty, autostash }
    }

    fn progress(&self) -> Result<Progress> {
        Ok(Progress { step: self.step, tip: Oid::from_str(&self.tip)?, built: self.built, skipped_empty: self.skipped_empty })
    }

    fn at(&mut self, p: &Progress) {
        (self.step, self.tip, self.built, self.skipped_empty) = (p.step, p.tip.to_string(), p.built, p.skipped_empty);
    }
}

const SAVED: &str = "squirken.json";

/// Plan rebasing the checked-out branch onto `base` (a commit hex oid): every
/// commit of the branch not in `base` (from their merge base up to HEAD),
/// oldest first, all set to pick.
pub fn plan(repo: &Repository, base: &str) -> Result<RebasePlan> {
    let (branch, tip) = checked_out_branch(repo)?;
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
        steps.push(step_of(&commit));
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
        picks: false,
    })
}

/// A todo-list step picking `commit`.
fn step_of(commit: &git2::Commit) -> RebaseStep {
    RebaseStep {
        oid: commit.id().to_string(),
        short_oid: super::short_oid(&commit.id()),
        summary: commit.summary().ok().flatten().unwrap_or("").to_string(),
        author: commit.author().name().unwrap_or("").to_string(),
        action: RebaseAction::Pick,
    }
}

/// Plan melding `oids` (consecutive commits of the checked-out branch, in any order) into the oldest one.
pub fn squash_plan(repo: &Repository, oids: &[String]) -> Result<RebasePlan> {
    let oids = oldest_first(repo, oids)?;
    if oids.len() < 2 {
        return Err(GitError::Message("pick at least two commits to squash".into()));
    }
    let (branch, tip) = checked_out_branch(repo)?;
    for &oid in &oids {
        if oid != tip && !repo.graph_descendant_of(tip, oid)? {
            return Err(GitError::Message(format!("only commits of '{branch}' can be squashed")));
        }
    }
    let commit = repo.find_commit(oids[0])?;
    if commit.parent_count() != 1 {
        return Err(GitError::Message(format!(
            "{} can't be squashed: it has no single parent to rebase onto",
            super::short_oid(&commit.id())
        )));
    }
    let mut plan = plan(repo, &commit.parent_id(0)?.to_string())?;
    // Every commit is on the branch: only a merge commit is missing from the plan.
    let mut at = oids
        .iter()
        .map(|oid| {
            let hex = oid.to_string();
            plan.steps.iter().position(|s| s.oid == hex)
        })
        .collect::<Option<Vec<usize>>>()
        .ok_or_else(|| GitError::Message("merge commits can't be squashed".into()))?;
    at.sort_unstable();
    if at.windows(2).any(|w| w[1] != w[0] + 1) {
        return Err(GitError::Message("only consecutive commits can be squashed together".into()));
    }
    for &i in &at[1..] {
        plan.steps[i].action = RebaseAction::Squash;
    }
    Ok(plan)
}

/// Plan cherry-picking `oids` (oldest first whatever their order) onto the checked-out branch, as a rebase whose base is its tip.
pub fn pick_plan(repo: &Repository, oids: &[String]) -> Result<RebasePlan> {
    if oids.is_empty() {
        return Err(GitError::Message("pick at least one commit".into()));
    }
    if repo.head_detached().unwrap_or(false) {
        return Err(GitError::Message("check out a branch first — the commits are picked onto it".into()));
    }
    let (branch, tip) = checked_out_branch(repo)?;
    let mut steps = Vec::with_capacity(oids.len());
    for oid in oldest_first(repo, oids)? {
        let commit = repo.find_commit(oid)?;
        let short = super::short_oid(&commit.id());
        if commit.parent_count() > 1 {
            return Err(GitError::Message(format!("{short} is a merge commit — pick it on its own")));
        }
        if commit.id() == tip || repo.graph_descendant_of(tip, commit.id())? {
            return Err(GitError::Message(format!("{short} is already on '{branch}'")));
        }
        steps.push(step_of(&commit));
    }
    Ok(RebasePlan {
        branch,
        base: tip.to_string(),
        base_short: super::short_oid(&tip),
        tip: tip.to_string(),
        steps,
        flattened_merges: 0,
        already_upstream: 0,
        picks: true,
    })
}

/// `oids` without duplicates, each commit before its descendants (oldest first).
fn oldest_first(repo: &Repository, oids: &[String]) -> Result<Vec<Oid>> {
    let set = oids.iter().map(|o| Oid::from_str(o)).collect::<std::result::Result<HashSet<Oid>, _>>()?;
    sorted_topologically(repo, set)
}

fn sorted_topologically(repo: &Repository, set: HashSet<Oid>) -> Result<Vec<Oid>> {
    let mut walk = repo.revwalk()?;
    walk.set_sorting(Sort::TOPOLOGICAL | Sort::TIME | Sort::REVERSE)?;
    for &oid in &set {
        walk.push(oid)?;
        // Hiding the parents outside the set stops the walk around the set's dates, not at the root.
        for parent in repo.find_commit(oid)?.parent_ids().filter(|p| !set.contains(p)) {
            walk.hide(parent)?;
        }
    }
    let walked = walk.collect::<std::result::Result<Vec<Oid>, _>>()?;
    // Commits hidden behind a gap's parent are never descendants of walked ones: they go first.
    let behind: HashSet<Oid> = set.into_iter().filter(|o| !walked.contains(o)).collect();
    let mut sorted = if behind.is_empty() { Vec::new() } else { sorted_topologically(repo, behind)? };
    sorted.extend(walked);
    Ok(sorted)
}

/// Like `git rebase`, move the checked-out branch up to `base` when it has no commits of its own past it: the short oid reached, `None` when it has some.
pub fn fast_forward(repo: &Repository, base: &str) -> Result<Option<String>> {
    let (branch, tip) = checked_out_branch(repo)?;
    let base_oid = Oid::from_str(base)?;
    if !repo.graph_descendant_of(base_oid, tip)? {
        return Ok(None);
    }
    super::repo::ensure_idle(repo)?;
    super::repo::advance_head(repo, base_oid, &format!("rebase: fast-forward {branch}"))?;
    Ok(Some(super::short_oid(&base_oid)))
}

/// The checked-out branch's name and tip; rebasing rewrites it, so a detached HEAD is refused.
fn checked_out_branch(repo: &Repository) -> Result<(String, Oid)> {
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
    Ok((branch, tip))
}

/// Patch ids of the base's own commits (those the branch doesn't have), skipping any touching a path the branch doesn't.
fn upstream_patch_ids(repo: &Repository, base: Oid, tip: Oid) -> Result<HashSet<Oid>> {
    let touched = branch_paths(repo, tip, base)?;
    let mut ids = HashSet::new();
    if touched.is_empty() {
        return Ok(ids);
    }
    let mut walk = repo.revwalk()?;
    walk.push(base)?;
    walk.hide(tip)?;
    for oid in walk {
        let commit = repo.find_commit(oid?)?;
        if commit.parent_count() != 1 {
            continue;
        }
        let diff = commit_diff(repo, &commit)?;
        if diff_paths(&diff).all(|p| touched.contains(p)) {
            ids.insert(diff.patchid(None)?);
        }
    }
    Ok(ids)
}

/// Every path the single-parent commits of `from` not in `hide` change.
fn branch_paths(repo: &Repository, from: Oid, hide: Oid) -> Result<HashSet<PathBuf>> {
    let mut walk = repo.revwalk()?;
    walk.push(from)?;
    walk.hide(hide)?;
    let mut paths = HashSet::new();
    for oid in walk {
        let commit = repo.find_commit(oid?)?;
        if commit.parent_count() == 1 {
            paths.extend(diff_paths(&commit_diff(repo, &commit)?).map(Path::to_path_buf));
        }
    }
    Ok(paths)
}

pub(super) fn diff_paths<'d>(diff: &'d git2::Diff<'_>) -> impl Iterator<Item = &'d Path> {
    diff.deltas().flat_map(|d| [d.old_file().path(), d.new_file().path()]).flatten()
}

/// The change a single-parent commit makes, independent of where it sits.
fn patch_id(repo: &Repository, commit: &git2::Commit) -> Result<Oid> {
    Ok(commit_diff(repo, commit)?.patchid(None)?)
}

/// A single-parent commit's diff, set up for a patch id.
fn commit_diff<'r>(repo: &'r Repository, commit: &git2::Commit) -> Result<git2::Diff<'r>> {
    let parent = commit.parent(0)?.tree()?;
    // Without binary content, two different edits of one binary file would share a patch id.
    let mut opts = git2::DiffOptions::new();
    opts.show_binary(true);
    Ok(repo.diff_tree_to_tree(Some(&parent), Some(&commit.tree()?), Some(&mut opts))?)
}

/// Run `plan` (`autostash` setting local changes aside meanwhile); on a conflicting step `stop` leaves it to resolve, else nothing changes.
pub fn run(repo_path: &Path, plan: &RebasePlan, identity: &Identity, autostash: bool, stop: bool) -> Result<RebaseRun> {
    if let Some(problem) = plan.problem() {
        return Err(GitError::Message(problem));
    }
    let mut repo = super::repo::open(repo_path)?;
    preflight(&repo, plan, !autostash)?;
    let committer = super::repo::signature(&repo, identity)?;
    let start = Progress { step: 0, tip: Oid::from_str(&plan.base)?, built: 0, skipped_empty: 0 };

    match replay(&repo, plan, &committer, start)? {
        Replayed::Done(p) => {
            // Everything applied: move the working tree, then the branch.
            let stash = if autostash {
                Some(stash::around(&mut repo, |repo| finish(repo, plan, p.tip))?)
            } else {
                finish(&repo, plan, p.tip)?;
                None
            };
            Ok(RebaseRun::Finished(outcome(plan, &p, stash)))
        }
        Replayed::Conflict(_, files) if !stop => Ok(RebaseRun::WouldConflict(files)),
        Replayed::Conflict(p, _) => {
            let autostash = if autostash { stash::save_auto(&mut repo)? } else { None };
            let saved = Saved::new(plan, &p, autostash);
            let stopped = stop_at(&repo, &saved);
            if stopped.is_err()
                && let Some(oid) = &saved.autostash
            {
                stash::pop_auto(&mut repo, oid);
            }
            stopped
        }
    }
}

/// Commit the resolved step with `message`, then replay the rest — to the end, or the next conflict where it stops again.
pub fn resume(repo_path: &Path, message: &str, identity: &Identity) -> Result<RebaseRun> {
    let mut repo = super::repo::open(repo_path)?;
    let Some(mut saved) = read_saved(&repo) else {
        return Err(GitError::Message("this rebase was started outside Squirken — continue it with git".into()));
    };
    if message.trim().is_empty() {
        return Err(GitError::Message("commit message is empty".into()));
    }
    let committer = super::repo::signature(&repo, identity)?;
    let mut p = saved.progress()?;
    commit_resolved(&repo, &saved.plan.steps[p.step], message.trim(), &committer, &mut p)?;
    // The working tree holds the resolved step: HEAD follows it before the rest is checked out.
    repo.set_head_detached(p.tip)?;
    p.step += 1;

    match replay(&repo, &saved.plan, &committer, p)? {
        Replayed::Done(p) => {
            finish(&repo, &saved.plan, p.tip)?;
            clear_state(&repo)?;
            let stash = saved.autostash.as_deref().map(|oid| stash::pop_auto(&mut repo, oid));
            Ok(RebaseRun::Finished(outcome(&saved.plan, &p, stash)))
        }
        Replayed::Conflict(p, _) => {
            saved.at(&p);
            stop_at(&repo, &saved)
        }
    }
}

/// Commit the stopped `step` as the index resolved it.
fn commit_resolved(repo: &Repository, step: &RebaseStep, message: &str, committer: &Signature, p: &mut Progress) -> Result<()> {
    let mut index = merge::fresh_index(repo)?;
    if index.has_conflicts() {
        return Err(GitError::Message("resolve every conflict before continuing the rebase".into()));
    }
    let tree = repo.find_tree(index.write_tree()?)?;
    let commit = repo.find_commit(Oid::from_str(&step.oid)?)?;
    commit_step(repo, step, &commit, &tree, message, committer, p)
}

/// Abandon the stopped rebase (ours or git's): back to the branch as it was, local changes restored.
pub(crate) fn abort(repo: &mut Repository) -> Result<()> {
    let missing = || GitError::Message("no rebase in progress".into());
    let head_name = read_state(repo, "head-name").ok_or_else(missing)?;
    let orig = Oid::from_str(&read_state(repo, "orig-head").ok_or_else(missing)?)?;
    let saved = read_saved(repo);
    // git's `--autostash` keeps its stash only in `rebase-merge/autostash`: list it before the state goes.
    let git_autostash = read_state(repo, "autostash");
    if let Some(oid) = &git_autostash {
        stash::store(repo, Oid::from_str(oid)?, "autostash")?;
    }
    repo.reset(repo.find_commit(orig)?.as_object(), ResetType::Hard, None)?;
    // A rebase of a detached HEAD has no branch to go back to.
    if head_name.starts_with("refs/") {
        repo.set_head(&head_name)?;
    }
    clear_state(repo)?;
    if let Some(oid) = saved.and_then(|s| s.autostash).or(git_autostash)
        && stash::pop_auto(repo, &oid) == AutoStashOutcome::SwitchedStashKept
    {
        return Err(GitError::Message(
            "rebase aborted, but restoring your local changes hit a conflict — they're saved in a stash".into(),
        ));
    }
    Ok(())
}

/// The rebase in progress (ours or git's) and its prepared message, for `merge::ongoing`.
pub(crate) fn ongoing(repo: &Repository) -> Option<(Operation, String)> {
    let head_name = read_state(repo, "head-name")?;
    let branch = head_name.strip_prefix("refs/heads/").unwrap_or(&head_name).to_string();
    let step = read_state(repo, "msgnum")?.parse().ok()?;
    let total = read_state(repo, "end")?.parse().ok()?;
    let message = merge::strip_comments(&read_state(repo, "message").unwrap_or_default());
    let (ours, picks) = read_saved(repo).map_or((false, false), |s| (true, s.plan.picks));
    Some((Operation::Rebase { branch, step, total, ours, picks }, message))
}

fn state_dir(repo: &Repository) -> std::path::PathBuf {
    repo.path().join("rebase-merge")
}

fn read_state(repo: &Repository, name: &str) -> Option<String> {
    std::fs::read_to_string(state_dir(repo).join(name)).ok().map(|s| s.trim().to_string())
}

fn read_saved(repo: &Repository) -> Option<Saved> {
    serde_json::from_str(&read_state(repo, SAVED)?).ok()
}

enum Replayed {
    Done(Progress),
    /// Stopped before the step that conflicts in this many files.
    Conflict(Progress, usize),
}

/// Apply the steps from `p.step` in memory on top of `p.tip`, to the end or the first conflict.
fn replay(repo: &Repository, plan: &RebasePlan, committer: &Signature, mut p: Progress) -> Result<Replayed> {
    while p.step < plan.steps.len() {
        let step = &plan.steps[p.step];
        if step.action != RebaseAction::Drop {
            let commit = repo.find_commit(Oid::from_str(&step.oid)?)?;
            let mut index = repo.cherrypick_commit(&commit, &repo.find_commit(p.tip)?, 0, None)?;
            if index.has_conflicts() {
                return Ok(Replayed::Conflict(p, merge::conflict_count(&index)?));
            }
            let tree = repo.find_tree(index.write_tree_to(repo)?)?;
            let message = step_message(repo, step, &commit, &p)?;
            commit_step(repo, step, &commit, &tree, &message, committer, &mut p)?;
        }
        p.step += 1;
    }
    Ok(Replayed::Done(p))
}

/// Squash and fixup replace the commit built before them — unless that's the base (earlier picks all empty).
fn melds_into_tip(step: &RebaseStep, p: &Progress) -> bool {
    step.action.melds() && p.built > 0
}

/// The message `step` commits with on top of what's built so far.
fn step_message(repo: &Repository, step: &RebaseStep, commit: &git2::Commit, p: &Progress) -> Result<String> {
    let message = String::from_utf8_lossy(commit.message_bytes()).into_owned();
    if melds_into_tip(step, p) {
        let tip = repo.find_commit(p.tip)?;
        let base = String::from_utf8_lossy(tip.message_bytes()).into_owned();
        return Ok(match step.action {
            RebaseAction::Squash => format!("{}\n\n{}", base.trim_end(), message.trim_end()),
            _ => base,
        });
    }
    Ok(match &step.action {
        RebaseAction::Reword(subject) => reword(&message, subject),
        _ => message,
    })
}

/// Record `step`, its change resolved to `tree`, on top of what's built so far.
fn commit_step(
    repo: &Repository,
    step: &RebaseStep,
    commit: &git2::Commit,
    tree: &git2::Tree,
    message: &str,
    committer: &Signature,
    p: &mut Progress,
) -> Result<()> {
    let tip = repo.find_commit(p.tip)?;
    if melds_into_tip(step, p) {
        // Replace the tip with a commit holding both changes.
        let parents: Vec<git2::Commit> = tip.parents().collect();
        let parent_refs: Vec<&git2::Commit> = parents.iter().collect();
        p.tip = repo.commit(None, &tip.author(), committer, message, tree, &parent_refs)?;
        return Ok(());
    }
    // A pick that changes nothing on top of what's built is left out.
    if tree.id() == tip.tree_id() {
        p.skipped_empty += 1;
        return Ok(());
    }
    p.tip = repo.commit(None, &commit.author(), committer, message, tree, &[&tip])?;
    p.built += 1;
    Ok(())
}

fn outcome(plan: &RebasePlan, p: &Progress, stash: Option<AutoStashOutcome>) -> RebaseOutcome {
    RebaseOutcome {
        branch: plan.branch.clone(),
        commits: p.built,
        skipped_empty: p.skipped_empty,
        new_tip: super::short_oid(&p.tip),
        picks: plan.picks,
        stash,
    }
}

/// Stop on the saved step like `git rebase`: HEAD detached at what's built, the step's markers, the state git and `resume` read.
fn stop_at(repo: &Repository, saved: &Saved) -> Result<RebaseRun> {
    let p = saved.progress()?;
    let step = &saved.plan.steps[p.step];
    let commit = repo.find_commit(Oid::from_str(&step.oid)?)?;
    let tip = repo.find_commit(p.tip)?;
    let attached = !repo.head_detached()?;
    let back = repo.head()?.peel_to_commit()?.id();

    let mut checkout = CheckoutBuilder::new();
    checkout.safe();
    repo.checkout_tree(tip.as_object(), Some(&mut checkout))?;
    repo.set_head_detached(tip.id())?;
    let mut opts = CherrypickOptions::new();
    opts.checkout_builder(merge::conflict_checkout());
    if let Err(e) = repo.cherrypick(&commit, Some(&mut opts)) {
        if attached {
            repo.set_head(&format!("refs/heads/{}", saved.plan.branch))?;
        } else {
            repo.set_head_detached(back)?;
        }
        repo.checkout_head(Some(CheckoutBuilder::new().force()))?;
        return Err(e.into());
    }
    let message = step_message(repo, step, &commit, &p)?;
    let author = if melds_into_tip(step, &p) { tip.author() } else { commit.author() };
    write_state(repo, saved, &commit, &message, &author)?;
    Ok(RebaseRun::Stopped(merge::conflict_count(&merge::fresh_index(repo)?)?))
}

/// The `rebase-merge/` files of a stopped `git rebase -i`, plus ours.
fn write_state(repo: &Repository, saved: &Saved, commit: &git2::Commit, message: &str, author: &Signature) -> Result<()> {
    let plan = &saved.plan;
    let kept: Vec<&RebaseStep> = plan.steps.iter().filter(|s| s.action != RebaseAction::Drop).collect();
    let done = plan.steps[..=saved.step].iter().filter(|s| s.action != RebaseAction::Drop).count();
    let todo = |steps: &[&RebaseStep]| -> String {
        steps.iter().map(|s| format!("{} {} {}\n", s.action.verb(), s.oid, s.summary)).collect()
    };
    let json = serde_json::to_string(saved).map_err(|e| GitError::Message(e.to_string()))?;
    let dir = state_dir(repo);
    std::fs::create_dir_all(&dir)?;
    for (name, text) in [
        ("head-name", format!("refs/heads/{}\n", plan.branch)),
        ("onto", format!("{}\n", plan.base)),
        ("orig-head", format!("{}\n", plan.tip)),
        ("interactive", String::new()),
        ("msgnum", format!("{done}\n")),
        ("end", format!("{}\n", kept.len())),
        ("done", todo(&kept[..done])),
        ("git-rebase-todo", todo(&kept[done..])),
        ("message", message.to_string()),
        ("author-script", author_script(author)),
        (SAVED, json),
    ] {
        std::fs::write(dir.join(name), text)?;
    }
    std::fs::write(repo.path().join("MERGE_MSG"), message)?;
    std::fs::write(repo.path().join("REBASE_HEAD"), format!("{}\n", commit.id()))?;
    // The cherry-pick that wrote the conflicts belongs to the rebase.
    remove_if_present(&repo.path().join("CHERRY_PICK_HEAD"))
}

/// `GIT_AUTHOR_*` lines as git writes them, quoted for the shell.
fn author_script(author: &Signature) -> String {
    let quote = |s: &str| format!("'{}'", s.replace('\'', "'\\''"));
    let when = author.when();
    let offset = when.offset_minutes();
    let date = format!(
        "@{} {}{:02}{:02}",
        when.seconds(),
        if offset < 0 { '-' } else { '+' },
        offset.abs() / 60,
        offset.abs() % 60
    );
    format!(
        "GIT_AUTHOR_NAME={}\nGIT_AUTHOR_EMAIL={}\nGIT_AUTHOR_DATE={}\n",
        quote(author.name().unwrap_or("")),
        quote(author.email().unwrap_or("")),
        quote(&date)
    )
}

/// Leave the rebase state (git's files and ours).
fn clear_state(repo: &Repository) -> Result<()> {
    repo.cleanup_state()?;
    remove_if_present(&state_dir(repo))?;
    remove_if_present(&repo.path().join("REBASE_HEAD"))
}

/// Check out the rebased tip, move the branch there (HEAD on it) and keep the old tip in `ORIG_HEAD`.
fn finish(repo: &Repository, plan: &RebasePlan, tip: Oid) -> Result<()> {
    let old_tip = Oid::from_str(&plan.tip)?;
    let mut checkout = CheckoutBuilder::new();
    checkout.safe();
    repo.checkout_tree(repo.find_commit(tip)?.as_object(), Some(&mut checkout))?;
    let refname = format!("refs/heads/{}", plan.branch);
    repo.find_reference(&refname)?.set_target(
        tip,
        &format!("rebase -i (finish): {} onto {}", plan.branch, plan.base_short),
    )?;
    repo.set_head(&refname)?;
    repo.reference("ORIG_HEAD", old_tip, true, "rebase -i: previous tip")?;
    Ok(())
}

/// The repo must be idle, on the planned branch at the planned tip, and with `clean`, have no tracked changes.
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
    if clean {
        super::repo::ensure_clean(repo, "rebasing")?;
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

    fn done(run: Result<RebaseRun>) -> RebaseOutcome {
        match run.unwrap() {
            RebaseRun::Finished(out) => out,
            other => panic!("{other:?}"),
        }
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
        done(run(t.path(), &p, &identity(), false, false));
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
        done(run(t.path(), &p, &identity(), false, false));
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
    fn branch_behind_the_base_fast_forwards() {
        let (t, base, m1) = diverged();
        t.repo.branch("behind", &t.repo.find_commit(base).unwrap(), false).unwrap();
        t.checkout("behind");
        std::fs::write(t.path().join("local.txt"), "untracked edit").unwrap();
        let to = fast_forward(&t.repo, &m1.to_string()).unwrap();
        assert_eq!(to, Some(crate::git::short_oid(&m1)));
        let head = t.repo.head().unwrap();
        assert_eq!((head.shorthand().unwrap(), head.target()), ("behind", Some(m1)));
        assert!(t.path().join("m.txt").exists());
        assert!(t.path().join("local.txt").exists());
    }

    #[test]
    fn diverged_branch_does_not_fast_forward() {
        let (t, _, m1) = diverged();
        assert_eq!(fast_forward(&t.repo, &m1.to_string()).unwrap(), None);
    }

    #[test]
    fn reorder_drop_and_reword() {
        let (t, base) = linear();
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        // c, then b reworded; a dropped.
        p.steps.swap(0, 2);
        p.steps[1].action = RebaseAction::Reword("better b".into());
        p.steps[2].action = RebaseAction::Drop;
        let out = done(run(t.path(), &p, &identity(), false, false));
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
        let out = done(run(t.path(), &p, &identity(), false, false));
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
        let out = done(run(t.path(), &p, &identity(), false, false));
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
        assert!(run(t.path(), &p, &identity(), false, false).is_err());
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
        assert_eq!(run(t.path(), &p, &identity(), false, false).unwrap(), RebaseRun::WouldConflict(1));
        assert_eq!(t.repo.head().unwrap().target().unwrap(), before);
        assert_eq!(std::fs::read_to_string(t.path().join("f.txt")).unwrap(), "three\n");
        assert_eq!(t.repo.state(), git2::RepositoryState::Clean);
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

        done(run(t.path(), &p, &identity(), false, false));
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
        let err = run(t.path(), &p, &identity(), false, false).unwrap_err();
        assert!(err.to_string().contains("commit or stash"));
    }

    #[test]
    fn autostash_carries_local_changes_across() {
        let (mut t, base) = linear();
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        p.steps[0].action = RebaseAction::Drop;
        std::fs::write(t.path().join("b.txt"), "edited").unwrap();
        std::fs::write(t.path().join("new.txt"), "untracked").unwrap();
        let out = done(run(t.path(), &p, &identity(), true, false));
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
        let out = done(run(t.path(), &p, &identity(), true, false));
        assert_eq!(out.stash, Some(AutoStashOutcome::SwitchedStashKept));
        assert!(!t.path().join("a.txt").exists(), "a.txt dropped with its commit");
        assert_eq!(stash::list(&mut t.repo).unwrap().len(), 1, "the edit waits in the stash");
    }

    /// base → "to two" → "to three" → "add g": dropping "to two" makes "to three" conflict.
    fn conflicting() -> (TestRepo, RebasePlan) {
        let t = TestRepo::new();
        let base = t.commit_file("f.txt", "one\n", "base");
        t.commit_file("f.txt", "two\n", "to two");
        t.commit_file("f.txt", "three\n", "to three");
        t.commit_file("g.txt", "g", "add g");
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        p.steps[0].action = RebaseAction::Drop;
        (t, p)
    }

    #[test]
    fn stops_on_a_conflict_then_resumes() {
        let (t, p) = conflicting();
        assert_eq!(run(t.path(), &p, &identity(), false, true).unwrap(), RebaseRun::Stopped(1));
        assert!(t.repo.head_detached().unwrap(), "HEAD detached at the commits built so far");
        let ongoing = merge::ongoing(&t.repo).unwrap().unwrap();
        let branch = p.branch.clone();
        assert_eq!(ongoing.op, Operation::Rebase { branch, step: 1, total: 2, ours: true, picks: false });
        assert_eq!(ongoing.conflicts, ["f.txt"]);
        assert_eq!(ongoing.message, "to three");
        assert!(std::fs::read_to_string(t.path().join("f.txt")).unwrap().contains("<<<<<<<"));

        assert!(resume(t.path(), "to three", &identity()).is_err(), "conflicts left");
        merge::resolve_file(&t.repo, "f.txt", merge::Pick::Theirs).unwrap();
        let out = done(resume(t.path(), "to three, resolved", &identity()));
        assert_eq!(out.commits, 2);
        assert_eq!(subjects(&t), ["base", "to three, resolved", "add g"]);
        assert_eq!(t.repo.head().unwrap().shorthand().unwrap(), p.branch);
        assert_eq!(t.repo.state(), git2::RepositoryState::Clean);
        assert!(!t.repo.path().join("rebase-merge").exists());
        assert!(!t.repo.path().join("REBASE_HEAD").exists());
    }

    #[test]
    fn abort_goes_back_to_the_branch_with_its_local_changes() {
        let (mut t, p) = conflicting();
        std::fs::write(t.path().join("g.txt"), "local").unwrap();
        assert_eq!(run(t.path(), &p, &identity(), true, true).unwrap(), RebaseRun::Stopped(1));
        assert_eq!(stash::list(&mut t.repo).unwrap().len(), 1, "local changes stashed meanwhile");

        merge::abort(t.path()).unwrap();
        assert_eq!(t.repo.head().unwrap().shorthand().unwrap(), p.branch);
        assert_eq!(t.repo.head().unwrap().target().unwrap().to_string(), p.tip);
        assert_eq!(t.repo.state(), git2::RepositoryState::Clean);
        assert_eq!(std::fs::read_to_string(t.path().join("f.txt")).unwrap(), "three\n");
        assert_eq!(std::fs::read_to_string(t.path().join("g.txt")).unwrap(), "local");
        assert!(stash::list(&mut t.repo).unwrap().is_empty());
    }

    #[test]
    fn aborting_a_git_rebase_restores_its_auto_stash() {
        let (mut t, p) = conflicting();
        // As `git rebase --autostash` leaves it: the stash commit named only in `rebase-merge/autostash`.
        std::fs::write(t.path().join("g.txt"), "local").unwrap();
        let oid = stash::save_auto(&mut t.repo).unwrap().unwrap();
        t.repo.stash_drop(0).unwrap();
        run(t.path(), &p, &identity(), false, true).unwrap();
        let dir = t.repo.path().join("rebase-merge");
        std::fs::remove_file(dir.join(SAVED)).unwrap();
        std::fs::write(dir.join("autostash"), format!("{oid}\n")).unwrap();
        assert!(matches!(merge::ongoing(&t.repo).unwrap().unwrap().op, Operation::Rebase { ours: false, .. }));

        merge::abort(t.path()).unwrap();
        assert_eq!(std::fs::read_to_string(t.path().join("g.txt")).unwrap(), "local");
        assert!(stash::list(&mut t.repo).unwrap().is_empty());
    }

    #[test]
    fn resume_restores_the_auto_stash_at_the_end() {
        let (mut t, p) = conflicting();
        std::fs::write(t.path().join("g.txt"), "local").unwrap();
        run(t.path(), &p, &identity(), true, true).unwrap();
        merge::resolve_file(&t.repo, "f.txt", merge::Pick::Theirs).unwrap();
        let out = done(resume(t.path(), "to three", &identity()));
        assert_eq!(out.stash, Some(AutoStashOutcome::Restored));
        assert_eq!(std::fs::read_to_string(t.path().join("g.txt")).unwrap(), "local");
        assert!(stash::list(&mut t.repo).unwrap().is_empty());
    }

    #[test]
    fn a_squash_that_conflicts_melds_once_resolved() {
        let t = TestRepo::new();
        let base = t.commit_file("f.txt", "one\n", "base");
        t.commit_file("g.txt", "g", "add g");
        t.commit_file("f.txt", "two\n", "to two");
        t.commit_file("f.txt", "three\n", "to three");
        let mut p = plan(&t.repo, &base.to_string()).unwrap();
        p.steps[1].action = RebaseAction::Drop;
        p.steps[2].action = RebaseAction::Squash;
        assert_eq!(run(t.path(), &p, &identity(), false, true).unwrap(), RebaseRun::Stopped(1));
        let message = merge::ongoing(&t.repo).unwrap().unwrap().message;
        assert_eq!(message, "add g\n\nto three");
        merge::resolve_file(&t.repo, "f.txt", merge::Pick::Theirs).unwrap();
        done(resume(t.path(), &message, &identity()));
        assert_eq!(subjects(&t), ["base", "add g"]);
        assert_eq!(std::fs::read_to_string(t.path().join("f.txt")).unwrap(), "three\n");
    }

    #[test]
    fn git_reads_the_stopped_state() {
        let (t, p) = conflicting();
        run(t.path(), &p, &identity(), false, true).unwrap();
        let dir = t.repo.path().join("rebase-merge");
        assert_eq!(t.repo.state(), git2::RepositoryState::RebaseInteractive);
        let todo = std::fs::read_to_string(dir.join("git-rebase-todo")).unwrap();
        assert!(todo.starts_with("pick ") && todo.contains("add g"), "{todo}");
        let author = std::fs::read_to_string(dir.join("author-script")).unwrap();
        assert!(author.contains("GIT_AUTHOR_NAME='Test User'"), "{author}");
    }

    fn hex(oids: &[Oid]) -> Vec<String> {
        oids.iter().map(Oid::to_string).collect()
    }

    #[test]
    fn squash_plan_melds_consecutive_commits() {
        let (t, _) = linear();
        let a = t.repo.revparse_single("HEAD~2").unwrap().id();
        let b = t.repo.revparse_single("HEAD~1").unwrap().id();
        let p = squash_plan(&t.repo, &hex(&[b, a])).unwrap();
        let actions: Vec<_> = p.steps.iter().map(|s| s.action.clone()).collect();
        assert_eq!(actions, [RebaseAction::Pick, RebaseAction::Squash, RebaseAction::Pick]);
        done(run(t.path(), &p, &identity(), false, false));
        assert_eq!(subjects(&t), ["base", "add a", "add c"]);
        let melded = t.repo.revparse_single("HEAD~1").unwrap().peel_to_commit().unwrap();
        assert_eq!(melded.message().unwrap().trim_end(), "add a\n\nadd b\n\nwhy b");
        assert!(t.path().join("b.txt").exists());
    }

    #[test]
    fn squash_plan_refuses_gaps_and_other_branches() {
        let (t, _, m1) = diverged();
        let tip = t.repo.head().unwrap().target().unwrap();
        let f1 = t.repo.find_commit(tip).unwrap().parent_id(0).unwrap();
        let err = squash_plan(&t.repo, &hex(&[m1, tip])).unwrap_err();
        assert!(err.to_string().contains("can be squashed"), "{err}");
        assert!(squash_plan(&t.repo, &hex(&[f1])).is_err(), "one commit alone");

        let (t, base) = linear();
        let tip = t.repo.head().unwrap().target().unwrap();
        let a = t.repo.revparse_single("HEAD~2").unwrap().id();
        let err = squash_plan(&t.repo, &hex(&[a, tip])).unwrap_err();
        assert!(err.to_string().contains("consecutive"), "{err}");
        assert!(squash_plan(&t.repo, &hex(&[base, a])).is_err(), "the root has no parent");
    }

    #[test]
    fn pick_plan_replays_commits_onto_the_branch() {
        let t = TestRepo::new();
        t.commit_file("base.txt", "base", "base");
        t.branch("target");
        let x = t.commit_file("x.txt", "x", "add x");
        let y = t.commit_file("y.txt", "y", "add y");
        t.checkout("target");
        t.commit_file("t.txt", "t", "add t");
        let p = pick_plan(&t.repo, &hex(&[y, x])).unwrap();
        assert!(p.picks);
        let out = done(run(t.path(), &p, &identity(), true, false));
        assert!(out.picks);
        assert_eq!(out.commits, 2);
        assert_eq!(subjects(&t), ["base", "add t", "add x", "add y"]);
        let head = t.repo.head().unwrap();
        assert_eq!(head.shorthand().unwrap(), "target");
        assert_eq!(head.peel_to_commit().unwrap().author().name().unwrap(), "Test User");
    }

    #[test]
    fn oldest_first_orders_across_a_gap() {
        let (t, base) = linear();
        let tip = t.repo.head().unwrap().target().unwrap();
        let a = t.repo.revparse_single("HEAD~2").unwrap().id();
        assert_eq!(oldest_first(&t.repo, &hex(&[tip, base, a, tip])).unwrap(), [base, a, tip]);
    }

    #[test]
    fn pick_plan_refuses_commits_already_on_the_branch() {
        let (t, _) = linear();
        let tip = t.repo.head().unwrap().target().unwrap();
        let err = pick_plan(&t.repo, &hex(&[tip])).unwrap_err();
        assert!(err.to_string().contains("already on"), "{err}");
    }

    #[test]
    fn a_conflicting_pick_stops_then_resumes() {
        let t = TestRepo::new();
        t.commit_file("f.txt", "one\n", "base");
        t.branch("target");
        let x = t.commit_file("f.txt", "two\n", "to two");
        let y = t.commit_file("g.txt", "g", "add g");
        t.checkout("target");
        t.commit_file("f.txt", "other\n", "other");
        let p = pick_plan(&t.repo, &hex(&[x, y])).unwrap();
        let before = t.repo.head().unwrap().target().unwrap();
        assert_eq!(run(t.path(), &p, &identity(), true, false).unwrap(), RebaseRun::WouldConflict(1));
        assert_eq!(t.repo.head().unwrap().target().unwrap(), before);

        assert_eq!(run(t.path(), &p, &identity(), true, true).unwrap(), RebaseRun::Stopped(1));
        assert!(matches!(merge::ongoing(&t.repo).unwrap().unwrap().op, Operation::Rebase { picks: true, .. }));
        merge::resolve_file(&t.repo, "f.txt", merge::Pick::Theirs).unwrap();
        done(resume(t.path(), "to two", &identity()));
        assert_eq!(subjects(&t), ["base", "other", "to two", "add g"]);
        assert_eq!(t.repo.head().unwrap().shorthand().unwrap(), "target");
    }
}
