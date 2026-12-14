//! End-to-end tests of the controller against throwaway repositories: commands
//! go in, every effect is run to completion on a real tokio runtime, and the
//! resulting state and events are checked — exactly what a front end sees.

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};

use futures::StreamExt;
use git2::Repository;

use super::command::Finished;
use super::*;
use crate::git::testutil::TestRepo;
use crate::settings::{Settings, Workspace};

/// Settings with one workspace per entry (in memory only: never saved).
fn settings(workspaces: &[(&str, &[&Path])]) -> Settings {
    let mut s = Settings::default();
    for (name, repos) in workspaces {
        let mut ws = Workspace::new(*name);
        for r in *repos {
            ws.add(canonical(r));
        }
        s.workspaces.push(ws);
    }
    s.ensure_workspace();
    s
}

fn canonical(p: &Path) -> PathBuf {
    crate::git::canonical(p)
}

/// Runs effects to quiescence, collecting every event.
struct Driver {
    rt: tokio::runtime::Runtime,
    core: Core,
    events: Vec<Event>,
}

impl Driver {
    fn new(settings: Settings) -> Self {
        let rt = tokio::runtime::Builder::new_multi_thread().enable_all().build().unwrap();
        let (core, boot) = Core::with_settings(settings);
        let mut d = Driver { rt, core, events: Vec::new() };
        d.settle(boot);
        d
    }

    /// Send a command and run everything it sets off; returns its events.
    fn send(&mut self, command: Command) -> Vec<Event> {
        let start = self.events.len();
        let update = self.core.update(command);
        self.settle(update);
        self.events[start..].to_vec()
    }

    fn settle(&mut self, update: Update) {
        let mut queue = vec![update];
        while let Some(update) = queue.pop() {
            self.events.extend(update.events);
            for effect in update.effects {
                let msgs: Vec<CoreMsg> = self.rt.block_on(effect.into_stream().collect());
                for msg in msgs {
                    queue.push(self.core.update(msg));
                }
            }
        }
    }

    /// Open `repo` and wait for it to load.
    fn open(&mut self, repo: &TestRepo) -> Vec<Event> {
        self.send(Command::OpenRepo(repo.workdir()))
    }
}

fn notices(events: &[Event], kind: NoticeKind) -> Vec<String> {
    events
        .iter()
        .filter_map(|e| match e {
            Event::Notify(k, text) if *k == kind => Some(text.clone()),
            _ => None,
        })
        .collect()
}

fn no_errors(events: &[Event]) {
    let errors = notices(events, NoticeKind::Error);
    assert!(errors.is_empty(), "unexpected errors: {errors:?}");
}

/// A bare `origin` for `t` in a tempdir, with HEAD's branch pushed upstream.
fn with_origin(d: &mut Driver, t: &TestRepo) -> (Repository, tempfile::TempDir) {
    let dir = tempfile::tempdir().unwrap();
    let bare = Repository::init_bare(dir.path()).unwrap();
    t.repo.remote("origin", dir.path().to_str().unwrap()).unwrap();
    let events = d.send(Command::Push);
    no_errors(&events);
    // Track the pushed branch, as `git push -u` would.
    no_errors(&d.send(Command::Fetch));
    let name = t.repo.head().unwrap().shorthand().unwrap().to_string();
    let mut branch = t.repo.find_branch(&name, git2::BranchType::Local).unwrap();
    branch.set_upstream(Some(&format!("origin/{name}"))).unwrap();
    (bare, dir)
}

#[test]
fn boot_opens_the_workspace_s_last_repo() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut s = settings(&[("W", &[t.path()])]);
    s.recent_repos.push(canonical(t.path()));
    let d = Driver::new(s);
    assert_eq!(d.core.repo_path.as_deref(), Some(canonical(t.path()).as_path()));
    assert!(matches!(d.events.first(), Some(Event::Navigate(View::History))));
    assert!(d.core.summaries.contains_key(&canonical(t.path())));
}

#[test]
fn opening_a_repo_loads_it_and_adds_it_to_the_workspace() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.commit_file("b", "2", "c2");
    t.branch("feature");
    let mut d = Driver::new(settings(&[("W", &[])]));
    assert!(matches!(d.events.first(), Some(Event::Navigate(View::Overview))));

    let graph_rev = d.core.graph_rev;
    let events = d.open(&t);
    no_errors(&events);
    assert!(events.iter().any(|e| matches!(e, Event::Navigate(View::History))));
    assert!(events.iter().any(|e| matches!(e, Event::RepoSwitched)));
    assert_eq!(d.core.graph.nodes.len(), 2);
    assert!(d.core.branches.iter().any(|b| b.name == "feature"));
    assert!(d.core.graph_rev > graph_rev);
    assert!(d.core.workspace().unwrap().contains(&canonical(t.path())));
    // The open repo is spelled exactly as the workspace lists it: front ends match them as strings.
    assert_eq!(d.core.workspace().unwrap().repos, vec![d.core.repo_path.clone().unwrap()]);
    assert_eq!(d.core.selection, Selection::None);
}

#[test]
fn a_load_that_outlives_a_workspace_switch_is_dropped() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("A", &[]), ("B", &[])]));

    // Start opening, but switch workspaces before the load lands.
    let opening = d.core.update(Command::OpenRepo(t.workdir()));
    d.send(Command::SelectWorkspace(1));
    d.settle(opening);
    assert_eq!(d.core.repo_path, None);
    assert!(d.core.graph.nodes.is_empty());
}

#[test]
fn a_dirtier_tree_updates_status_without_touching_the_graph() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.commit_file("b", "1", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    // Clean → dirty: the graph alone is rebuilt with its WIP row, not the whole repository.
    let decorations = d.core.internal.decorations.clone().unwrap();
    std::fs::write(t.path().join("a"), "2").unwrap();
    d.send(Command::PollWorkingTree);
    assert!(d.core.graph.nodes.iter().any(|n| n.is_wip));
    assert!(std::sync::Arc::ptr_eq(&decorations, d.core.internal.decorations.as_ref().unwrap()));

    // Still dirty, one more file: only `status` moves, the graph is not resent.
    let (graph_rev, revision) = (d.core.graph_rev, d.core.revision);
    std::fs::write(t.path().join("b"), "2").unwrap();
    d.send(Command::PollWorkingTree);
    assert_eq!(d.core.status.total_changes(), 2);
    assert_eq!(d.core.graph_rev, graph_rev);
    assert!(d.core.revision > revision);
}

#[test]
fn stage_commit_and_amend_round_trip() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    d.send(Command::SaveIdentity(Identity { name: "Dana".into(), email: "dana@example.com".into() }));

    std::fs::write(t.path().join("a"), "2").unwrap();
    d.send(Command::PollWorkingTree);
    assert_eq!(d.core.status.unstaged.len(), 1);
    // Dirty tree: the graph grew its WIP row.
    assert!(d.core.graph.nodes.iter().any(|n| n.is_wip));

    d.send(Command::StageAll);
    assert_eq!(d.core.status.staged.len(), 1);
    assert!(d.core.status.unstaged.is_empty());

    assert_eq!(notices(&d.send(Command::Commit("   ".into())), NoticeKind::Error).len(), 1);
    let events = d.send(Command::Commit("second".into()));
    no_errors(&events);
    assert!(events.iter().any(|e| matches!(e, Event::Composer(ComposerEdit::Clear))));
    assert!(notices(&events, NoticeKind::Success)[0].starts_with("Committed"));
    assert!(d.core.status.is_clean());
    assert_eq!(d.core.graph.nodes.len(), 2);

    // Ticking amend prefills the composer with HEAD's message, once.
    let events = d.send(Command::SetAmend(true));
    assert!(events.iter().any(|e| matches!(e, Event::Composer(ComposerEdit::Prefill(m)) if m.trim() == "second")));
    let events = d.send(Command::Commit("second, amended".into()));
    assert!(notices(&events, NoticeKind::Success)[0].starts_with("Amended"));
    assert!(!d.core.amend);
    assert_eq!(d.core.graph.nodes.len(), 2);
}

#[test]
fn selecting_a_commit_loads_its_details_and_first_diff() {
    let t = TestRepo::new();
    t.commit_file("a", "1\n", "c1");
    let c2 = t.commit_file("a", "1\n2\n", "c2").to_string();
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    let events = d.send(Command::SelectCommit(c2.clone()));
    no_errors(&events);
    assert_eq!(d.core.selection, Selection::Commit(c2.clone()));
    assert_eq!(d.core.commit_details.as_ref().unwrap().oid, c2);
    assert_eq!(d.core.diff_request, Some(DiffRequest::Commit { oid: c2, path: "a".into() }));
    assert!(!d.core.diff_rows.is_empty());

    let diff_rev = d.core.diff_rev;
    d.send(Command::CloseDrawer);
    assert_eq!(d.core.selection, Selection::None);
    assert!(d.core.diff_request.is_none());
    assert!(d.core.diff_rev > diff_rev);
}

#[test]
fn editing_a_working_tree_file_saves_it() {
    let t = TestRepo::new();
    t.commit_file("a", "1\n", "c1");
    std::fs::write(t.path().join("a"), "1\n2\n").unwrap();
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    d.send(Command::ShowDiff(DiffRequest::Unstaged("a".into())));
    assert!(d.core.diff_file.is_some());
    d.send(Command::StartEdit);
    assert_eq!(d.core.edit.as_ref().unwrap().file.on_disk, "1\n2\n");

    // Not dirty: saving is a no-op.
    d.send(Command::SaveEdit("ignored".into()));
    assert_eq!(std::fs::read_to_string(t.path().join("a")).unwrap(), "1\n2\n");

    d.send(Command::EditDirty(true));
    let events = d.send(Command::SaveEdit("1\n2\n3\n".into()));
    no_errors(&events);
    assert_eq!(std::fs::read_to_string(t.path().join("a")).unwrap(), "1\n2\n3\n");
    assert!(d.core.edit.is_none());
    // The diff on screen was re-read.
    assert!(d.core.diff_file.is_some());
}

#[test]
fn a_blocked_switch_prompts_then_auto_stashes() {
    let t = TestRepo::new();
    t.commit_file("a", "base", "c1");
    t.branch("other");
    t.commit_file("a", "main", "c2");
    std::fs::write(t.path().join("a"), "local edit").unwrap();
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    let events = d.send(Command::SwitchBranch("other".into()));
    let target = events.iter().find_map(|e| match e {
        Event::Prompt(Prompt::AutoStash(target)) => Some(target.clone()),
        _ => None,
    });
    assert_eq!(target, Some(AutoStashTarget::Branch("other".into())));
    assert!(d.core.busy.is_none());

    let events = d.send(Command::AutoStash(target.unwrap()));
    assert_eq!(d.core.head_branch().unwrap().name, "other");
    // Restoring "local edit" over "base" conflicts with nothing… or keeps the
    // stash; either way the switch happened and was reported.
    assert!(!notices(&events, NoticeKind::Success).is_empty() || !notices(&events, NoticeKind::Error).is_empty());
}

#[test]
fn create_branch_with_checkout_switches_to_it() {
    let t = TestRepo::new();
    let c1 = t.commit_file("a", "1", "c1");
    t.commit_file("a", "2", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    let events = d.send(Command::CreateBranch { name: "topic".into(), target: Some(c1.to_string()), checkout: true });
    no_errors(&events);
    let head = d.core.head_branch().unwrap();
    assert_eq!((head.name.as_str(), head.target.as_deref()), ("topic", Some(c1.to_string().as_str())));
}

#[test]
fn a_blocked_create_and_checkout_keeps_the_branch_and_prompts() {
    let t = TestRepo::new();
    let c1 = t.commit_file("a", "base", "c1");
    t.commit_file("a", "main", "c2");
    std::fs::write(t.path().join("a"), "local edit").unwrap();
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    let events = d.send(Command::CreateBranch { name: "topic".into(), target: Some(c1.to_string()), checkout: true });
    assert!(events.iter().any(|e| matches!(e, Event::Prompt(Prompt::AutoStash(AutoStashTarget::Branch(b))) if b == "topic")));
    assert!(d.core.branches.iter().any(|b| b.name == "topic"));
    assert!(d.core.busy.is_none());
}

#[test]
fn a_remote_branch_checks_out_detached() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let _origin = with_origin(&mut d, &t);
    let branch = t.repo.head().unwrap().shorthand().unwrap().to_string();
    let tip = t.repo.refname_to_id(&format!("refs/remotes/origin/{branch}")).unwrap();

    no_errors(&d.send(Command::CheckoutCommit(tip.to_string())));
    assert!(t.repo.head_detached().unwrap());
    assert_eq!(t.repo.head().unwrap().target(), Some(tip));
}

#[test]
fn a_merge_conflict_lands_on_the_first_conflict_and_abort_clears_it() {
    let t = TestRepo::new();
    t.commit_file("a", "base\n", "c1");
    t.branch("other");
    t.commit_file("a", "ours\n", "ours");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    d.send(Command::SwitchBranch("other".into()));
    t.commit_file("a", "theirs\n", "theirs");
    let main = d.core.branches.iter().find(|b| b.name != "other" && b.kind == crate::git::branch::BranchKind::Local);
    let main = main.unwrap().name.clone();
    d.send(Command::SwitchBranch(main));

    // Asked first: nothing changes until the user picks "resolve".
    let events = d.send(Command::MergeInto("other".into()));
    let op = events.iter().find_map(|e| match e {
        Event::Prompt(Prompt::Conflicts { op, files: 1 }) => Some(op.clone()),
        _ => None,
    });
    assert_eq!(op, Some(ConflictOp::Merge("other".into())));
    assert!(d.core.ongoing.is_none());

    let events = d.send(Command::ResolveConflicts(op.unwrap()));
    assert!(events.iter().any(|e| matches!(e, Event::Navigate(View::Changes))));
    assert!(events.iter().any(|e| matches!(e, Event::Composer(ComposerEdit::Prefill(_)))));
    assert_eq!(d.core.selection, Selection::WorkingTree);
    assert_eq!(d.core.ongoing.as_ref().unwrap().op, crate::git::merge::Operation::Merge);
    assert_eq!(d.core.diff_request, Some(DiffRequest::Unstaged("a".into())));
    assert_eq!(d.core.conflict.as_ref().unwrap().path, "a");

    let events = d.send(Command::Abort);
    assert!(events.iter().any(|e| matches!(e, Event::Composer(ComposerEdit::ClearIf(_)))));
    assert!(d.core.ongoing.is_none());
    assert!(d.core.conflict.is_none());
}

#[test]
fn stopping_on_conflicts_unticks_amend() {
    let t = TestRepo::new();
    t.commit_file("a", "base\n", "base");
    t.branch("side");
    let theirs = t.commit_file("a", "theirs\n", "theirs");
    t.checkout("side");
    t.commit_file("a", "ours\n", "ours");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    d.send(Command::SetAmend(true));
    assert!(d.core.amend);

    // Asked first, then resolved: the answer acts on the repository it was asked about.
    d.send(Command::CherryPick(theirs.to_string()));
    let events = d.send(Command::ResolveConflicts(ConflictOp::CherryPick(theirs.to_string())));
    assert!(!d.core.amend);
    assert!(events.iter().any(|e| matches!(e, Event::Composer(ComposerEdit::Prefill(m)) if m.starts_with("theirs"))));
}

#[test]
fn a_rebase_stopped_on_conflicts_goes_on_from_the_composer() {
    let t = TestRepo::new();
    let base = t.commit_file("f", "one\n", "base");
    t.commit_file("f", "two\n", "to two");
    t.commit_file("f", "three\n", "to three");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    no_errors(&d.send(Command::PlanRebase(base.to_string())));
    d.send(Command::RebaseSetAction(0, crate::git::rebase::RebaseAction::Drop));

    let events = d.send(Command::RunRebase { autostash: false });
    assert!(events.iter().any(|e| matches!(e, Event::Prompt(Prompt::Conflicts { .. }))));
    assert!(d.core.rebase.is_some(), "the editor stays open");

    let events = d.send(Command::ResolveConflicts(ConflictOp::Rebase { autostash: false }));
    assert!(events.iter().any(|e| matches!(e, Event::PromptClosed(PromptKind::RebaseEditor))));
    assert!(matches!(d.core.ongoing.as_ref().unwrap().op, crate::git::merge::Operation::Rebase { .. }));
    assert_eq!(d.core.conflict.as_ref().unwrap().path, "f");

    no_errors(&d.send(Command::ResolveFile { path: "f".into(), pick: crate::git::merge::Pick::Theirs }));
    assert!(d.core.ongoing.as_ref().unwrap().conflicts.is_empty());
    let events = d.send(Command::Commit("to three".into()));
    no_errors(&events);
    assert!(events.iter().any(|e| matches!(e, Event::Composer(ComposerEdit::Clear))));
    assert!(d.core.ongoing.is_none());
    assert_eq!(std::fs::read_to_string(t.path().join("f")).unwrap(), "three\n");
    assert!(!t.repo.head_detached().unwrap());
}

#[test]
fn squashing_commits_opens_the_editor_with_them_melded() {
    let t = TestRepo::new();
    t.commit_file("base", "base", "base");
    let a = t.commit_file("a", "a", "add a");
    let b = t.commit_file("b", "b", "add b");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    // Sent newest first, as the graph lists them.
    let events = d.send(Command::PlanSquash(vec![b.to_string(), a.to_string()]));
    no_errors(&events);
    assert!(events.iter().any(|e| matches!(e, Event::Prompt(Prompt::RebaseEditor))));
    let actions: Vec<_> = d.core.rebase.as_ref().unwrap().steps.iter().map(|s| s.action.clone()).collect();
    assert_eq!(actions, [crate::git::rebase::RebaseAction::Pick, crate::git::rebase::RebaseAction::Squash]);

    no_errors(&d.send(Command::RunRebase { autostash: false }));
    let head = t.repo.head().unwrap().peel_to_commit().unwrap();
    assert_eq!(head.message().unwrap().trim_end(), "add a\n\nadd b");
}

#[test]
fn cherry_picking_several_commits_applies_them_in_order() {
    let t = TestRepo::new();
    t.commit_file("base", "base", "base");
    t.branch("target");
    let x = t.commit_file("x", "x", "add x");
    let y = t.commit_file("y", "y", "add y");
    t.checkout("target");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let events = d.send(Command::CherryPickCommits(vec![y.to_string(), x.to_string()]));
    no_errors(&events);
    let note = &notices(&events, NoticeKind::Success)[0];
    assert!(note.starts_with("Cherry-picked 2 commits onto target"), "{note}");
    let head = t.repo.head().unwrap().peel_to_commit().unwrap();
    assert_eq!(head.summary().unwrap(), Some("add y"));
    assert_eq!(head.parent(0).unwrap().summary().unwrap(), Some("add x"));
}

#[test]
fn rebasing_a_branch_behind_its_base_fast_forwards() {
    let t = TestRepo::new();
    t.commit_file("f", "one\n", "base");
    t.branch("behind");
    let tip = t.commit_file("f", "two\n", "ahead");
    t.checkout("behind");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let events = d.send(Command::PlanRebase(tip.to_string()));
    no_errors(&events);
    assert!(!events.iter().any(|e| matches!(e, Event::Prompt(Prompt::RebaseEditor))));
    assert_eq!(notices(&events, NoticeKind::Success), [format!("Fast-forwarded to {}", crate::git::short_oid(&tip))]);
    assert_eq!(t.repo.head().unwrap().target(), Some(tip));
    assert_eq!(t.repo.head().unwrap().shorthand().unwrap(), "behind");
}

#[test]
fn sync_pushes_local_commits() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let (bare, _dir) = with_origin(&mut d, &t);

    let c2 = t.commit_file("b", "2", "c2");
    d.send(Command::Refresh);
    assert_eq!(d.core.head_branch().unwrap().ahead, 1);
    let events = d.send(Command::Sync);
    no_errors(&events);
    let branch = d.core.head_branch().unwrap().name.clone();
    assert_eq!(bare.refname_to_id(&format!("refs/heads/{branch}")).unwrap(), c2);
    assert!(notices(&events, NoticeKind::Success).iter().any(|n| n.starts_with("Pushed")));
    assert!(d.core.transfer.is_none());
}

#[test]
fn push_tag_sends_the_tag_to_the_remote() {
    let t = TestRepo::new();
    let c1 = t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let (bare, _dir) = with_origin(&mut d, &t);

    no_errors(&d.send(Command::CreateTag { name: "v1".into(), rev: None }));
    let events = d.send(Command::PushTag("v1".into()));
    no_errors(&events);
    assert_eq!(bare.refname_to_id("refs/tags/v1").unwrap(), c1);
    assert!(notices(&events, NoticeKind::Success).contains(&"Pushed tag v1 to origin".to_string()));
    assert!(d.core.transfer.is_none());
}

#[test]
fn a_rejected_push_prompts_for_force() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.commit_file("b", "2", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let (bare, _dir) = with_origin(&mut d, &t);

    // Rewrite the last commit: the remote now has history we dropped.
    let head = t.repo.head().unwrap().peel_to_commit().unwrap();
    t.repo.reset(head.parent(0).unwrap().as_object(), git2::ResetType::Hard, None).unwrap();
    let rewritten = t.commit_file("b", "rewritten", "rewritten");
    d.send(Command::Refresh);

    let events = d.send(Command::Push);
    assert!(events.iter().any(|e| matches!(e, Event::Prompt(Prompt::ForcePush { branch: Some(_) }))));
    let events = d.send(Command::ForcePush(None));
    no_errors(&events);
    let branch = d.core.head_branch().unwrap().name.clone();
    assert_eq!(bare.refname_to_id(&format!("refs/heads/{branch}")).unwrap(), rewritten);
}

/// A repository whose `origin/<branch>` is one commit ahead of its HEAD: a merge of it would move HEAD.
fn repo_behind(branch: &str) -> (TestRepo, git2::Oid) {
    let u = TestRepo::new();
    let head = u.commit_file("u", "1", "u1");
    {
        let parent = u.repo.find_commit(head).unwrap();
        let sig = git2::Signature::now("T", "t@example.com").unwrap();
        let tip = u.repo.commit(None, &sig, &sig, "u2", &parent.tree().unwrap(), &[&parent]).unwrap();
        u.repo.reference(&format!("refs/remotes/origin/{branch}"), tip, true, "test").unwrap();
    }
    (u, head)
}

#[test]
fn a_pull_needing_a_merge_never_merges_into_a_repo_opened_meanwhile() {
    let t = TestRepo::new();
    let c1 = t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let (_bare, _dir) = with_origin(&mut d, &t);
    let branch = d.core.head_branch().unwrap().name.clone();
    // The remote moves on while local history diverges: pulling needs a merge.
    t.commit_file("b", "remote", "remote");
    no_errors(&d.send(Command::Push));
    t.repo.reset(&t.repo.find_object(c1, None).unwrap(), git2::ResetType::Hard, None).unwrap();
    t.commit_file("c", "local", "local");
    d.send(Command::Refresh);

    let (u, u_head) = repo_behind(&branch);
    let pull = d.core.update(Command::Pull);
    no_errors(&d.send(Command::OpenRepo(u.workdir())));
    let start = d.events.len();
    d.settle(pull);
    let events = d.events[start..].to_vec();
    no_errors(&events);
    assert_eq!(u.repo.head().unwrap().target(), Some(u_head), "nothing merged into the repo now open");
    assert!(d.core.ongoing.is_none());
    assert_eq!(notices(&events, NoticeKind::Info), [format!("Fetched — merging origin/{branch} is left to do")]);
}

#[test]
fn a_question_about_another_repo_is_not_answered_on_this_one() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.commit_file("b", "2", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let (bare, _dir) = with_origin(&mut d, &t);
    let head = t.repo.head().unwrap().peel_to_commit().unwrap();
    t.repo.reset(head.parent(0).unwrap().as_object(), git2::ResetType::Hard, None).unwrap();
    t.commit_file("b", "rewritten", "rewritten");
    d.send(Command::Refresh);
    let events = d.send(Command::Push);
    assert!(events.iter().any(|e| matches!(e, Event::Prompt(Prompt::ForcePush { .. }))));

    // Answered once another repository is open: refused, the remote keeps its history.
    let other = TestRepo::new();
    other.commit_file("o", "1", "o1");
    d.open(&other);
    let events = d.send(Command::ForcePush(None));
    assert_eq!(notices(&events, NoticeKind::Info), ["That question was about a repository that is no longer open."]);
    let branch = t.repo.head().unwrap().shorthand().unwrap().to_string();
    assert_eq!(bare.refname_to_id(&format!("refs/heads/{branch}")).unwrap(), head.id());
}

#[test]
fn a_stale_operation_asks_nothing_about_the_repo_opened_meanwhile() {
    let t = TestRepo::new();
    t.commit_file("a", "base\n", "c1");
    t.branch("other");
    t.commit_file("a", "ours\n", "ours");
    let main = t.repo.head().unwrap().shorthand().unwrap().to_string();
    t.checkout("other");
    t.commit_file("a", "theirs\n", "theirs");
    t.checkout(&main);
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    let merge = d.core.update(Command::MergeInto("other".into()));
    let other = TestRepo::new();
    other.commit_file("o", "1", "o1");
    d.open(&other);
    let start = d.events.len();
    d.settle(merge);
    let events = &d.events[start..];
    assert!(!events.iter().any(|e| matches!(e, Event::Prompt(_))));
    assert_eq!(notices(events, NoticeKind::Info), ["A question about a repository that is no longer open was skipped."]);
}

#[test]
fn pushing_and_pulling_a_branch_other_than_head() {
    let t = TestRepo::new();
    let c1 = t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let (bare, _dir) = with_origin(&mut d, &t);
    let head = d.core.head_branch().unwrap().name.clone();

    // `feature` one commit ahead of HEAD, pushed: it gains an upstream.
    t.branch("feature");
    let sig = t.repo.signature().unwrap();
    let base = t.repo.find_commit(c1).unwrap();
    let tree = base.tree().unwrap();
    let c2 = t.repo.commit(Some("refs/heads/feature"), &sig, &sig, "c2", &tree, &[&base]).unwrap();
    let events = d.send(Command::PushBranch("feature".into()));
    no_errors(&events);
    assert_eq!(bare.refname_to_id("refs/heads/feature").unwrap(), c2);
    assert!(notices(&events, NoticeKind::Success).contains(&"Pushed feature".to_string()));

    // Moved back locally: pulling fast-forwards it without touching HEAD.
    t.repo.find_reference("refs/heads/feature").unwrap().set_target(c1, "test").unwrap();
    no_errors(&d.send(Command::PullBranch("feature".into())));
    assert_eq!(t.repo.refname_to_id("refs/heads/feature").unwrap(), c2);
    assert_eq!(d.core.head_branch().unwrap().name, head);
    assert_eq!(t.repo.head().unwrap().target(), Some(c1));

    // Rewritten: pulling fails, the force prompt names `feature`, and its answer pushes it.
    t.repo.find_reference("refs/heads/feature").unwrap().set_target(c1, "test").unwrap();
    let c3 = t.repo.commit(Some("refs/heads/feature"), &sig, &sig, "c3", &tree, &[&base]).unwrap();
    let events = d.send(Command::PullBranch("feature".into()));
    assert!(notices(&events, NoticeKind::Error).iter().any(|n| n.contains("has diverged")));
    let events = d.send(Command::PushBranch("feature".into()));
    assert!(events.iter().any(|e| matches!(e, Event::Prompt(Prompt::ForcePush { branch: Some(b) }) if b == "feature")));
    no_errors(&d.send(Command::ForcePush(Some("feature".into()))));
    assert_eq!(bare.refname_to_id("refs/heads/feature").unwrap(), c3);
    assert_eq!(bare.refname_to_id(&format!("refs/heads/{head}")).unwrap(), c1);
}

#[test]
fn stashing_picked_paths_and_popping_them_back() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.commit_file("b", "1", "c2");
    std::fs::write(t.path().join("a"), "2").unwrap();
    std::fs::write(t.path().join("b"), "2").unwrap();
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    assert_eq!(d.core.stashable_paths().len(), 2);

    let picked: BTreeSet<String> = ["a".to_string()].into();
    no_errors(&d.send(Command::SaveStash { message: "wip".into(), picked }));
    assert_eq!(d.core.stashes.len(), 1);
    assert_eq!(d.core.stashable_paths().len(), 1, "only `a` was stashed");

    let s = d.core.stashes[0].clone();
    no_errors(&d.send(Command::DropStash { index: s.index, oid: s.oid }));
    assert!(d.core.stashes.is_empty());
}

#[test]
fn worktrees_create_open_remove_and_prune() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.branch("feature");
    t.branch("old");
    let dir = tempfile::tempdir().unwrap();
    let (wt, gone) = (dir.path().join("wt"), dir.path().join("gone"));
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    assert_eq!(d.core.worktrees.len(), 1);

    let create = |path: &Path, branch: &str, open: bool| Command::CreateWorktree {
        path: path.to_path_buf(),
        branch: branch.into(),
        new_from: None,
        open,
    };
    no_errors(&d.send(create(&gone, "old", false)));
    assert_eq!(d.core.worktrees.len(), 2);
    no_errors(&d.send(create(&wt, "feature", true)));
    assert_eq!(d.core.repo_path.as_deref(), Some(canonical(&wt).as_path()));
    assert!(d.core.worktrees.iter().any(|w| w.current && w.branch.as_deref() == Some("feature")));

    d.open(&t);
    no_errors(&d.send(Command::RemoveWorktree { name: "wt".into(), force: false }));
    assert!(!wt.exists());
    std::fs::remove_dir_all(&gone).unwrap();
    no_errors(&d.send(Command::PruneWorktrees));
    assert_eq!(d.core.worktrees.len(), 1);
}

#[test]
fn ref_filter_hides_branches_and_persists_per_repo() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.branch("side");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    d.send(Command::SetBranchesHidden { refs: vec!["refs/heads/side".into()], hidden: true });
    assert!(d.core.ref_filter().hidden.contains("refs/heads/side"));
    assert!(d.core.settings.ref_filters.contains_key(&canonical(t.path())));
    d.send(Command::ClearRefFilter);
    assert!(!d.core.ref_filter().is_active());
    assert!(d.core.settings.ref_filters.is_empty());
}

#[test]
fn entering_a_workspace_opens_its_last_repo_or_the_one_asked() {
    let (a, b) = (TestRepo::new(), TestRepo::new());
    a.commit_file("a", "1", "c1");
    b.commit_file("b", "1", "c1");
    let mut d = Driver::new(settings(&[("A", &[a.workdir().as_path()]), ("B", &[b.workdir().as_path()])]));
    d.open(&a);

    // B has no recent repository: its overview.
    let events = d.send(Command::EnterWorkspace { index: 1, repo: None });
    assert_eq!(d.core.repo_path, None);
    assert!(matches!(events.iter().rev().find(|e| matches!(e, Event::Navigate(_))), Some(Event::Navigate(View::Overview))));

    let events = d.send(Command::EnterWorkspace { index: 1, repo: Some(canonical(&b.workdir())) });
    assert_eq!(d.core.repo_path, Some(canonical(&b.workdir())));
    assert!(matches!(events.iter().rev().find(|e| matches!(e, Event::Navigate(_))), Some(Event::Navigate(View::History))));

    d.send(Command::EnterWorkspace { index: 0, repo: None });
    assert_eq!(d.core.workspace().unwrap().name, "A");
    assert_eq!(d.core.repo_path, Some(canonical(&a.workdir())));

    d.send(Command::EnterWorkspace { index: 9, repo: Some(canonical(&b.workdir())) });
    assert_eq!(d.core.repo_path, Some(canonical(&a.workdir())), "no such workspace: nothing opens");
}

#[test]
fn workspaces_create_select_and_delete() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("A", &[])]));
    d.open(&t);

    let events = d.send(Command::CreateWorkspace("  B  ".into()));
    assert!(events.iter().any(|e| matches!(e, Event::WorkspaceSelected { changed: true })));
    assert!(events.iter().any(|e| matches!(e, Event::RepoClosed)));
    assert_eq!(d.core.workspace().unwrap().name, "B");
    assert_eq!(d.core.repo_path, None, "the repo isn't part of B");

    d.send(update_workspace(1, "Beta", None));
    assert_eq!(d.core.workspace().unwrap().name, "Beta");

    d.send(Command::DeleteWorkspace(1));
    assert_eq!(d.core.settings.workspaces.len(), 1);
    assert_eq!(d.core.workspace().unwrap().name, "A");
    // The last workspace can't be deleted.
    d.send(Command::DeleteWorkspace(0));
    assert_eq!(d.core.settings.workspaces.len(), 1);
}

fn update_workspace(index: usize, name: &str, icon: Option<IconChoice>) -> Command {
    Command::UpdateWorkspace { index, name: name.into(), identity: None, color: Some(0x2784d5), icon }
}

fn workspace_names(d: &Driver) -> Vec<&str> {
    d.core.settings.workspaces.iter().map(|ws| ws.name.as_str()).collect()
}

#[test]
fn moving_a_workspace_keeps_the_active_one() {
    let mut d = Driver::new(settings(&[("A", &[]), ("B", &[]), ("C", &[]), ("D", &[])]));
    d.send(Command::SelectWorkspace(1));

    d.send(Command::MoveWorkspace { from: 1, to: 3 });
    assert_eq!(workspace_names(&d), ["A", "C", "D", "B"]);
    assert_eq!(d.core.workspace().unwrap().name, "B");

    d.send(Command::MoveWorkspace { from: 0, to: 3 });
    assert_eq!(workspace_names(&d), ["C", "D", "B", "A"]);
    assert_eq!(d.core.workspace().unwrap().name, "B");

    d.send(Command::MoveWorkspace { from: 3, to: 0 });
    assert_eq!(workspace_names(&d), ["A", "C", "D", "B"]);
    assert_eq!(d.core.workspace().unwrap().name, "B");

    d.send(Command::MoveWorkspace { from: 1, to: 9 });
    assert_eq!(workspace_names(&d), ["A", "C", "D", "B"], "out of range: nothing moves");
}

#[test]
fn any_workspace_can_be_updated_or_deleted() {
    use crate::settings::WorkspaceIcon;
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("A", &[]), ("B", &[t.workdir().as_path()]), ("C", &[])]));
    d.send(Command::EnterWorkspace { index: 1, repo: Some(canonical(&t.workdir())) });

    d.send(update_workspace(0, "Alpha", Some(IconChoice::Symbol("rocket".into()))));
    let alpha = &d.core.settings.workspaces[0];
    assert_eq!((alpha.name.as_str(), alpha.color), ("Alpha", Some(0x2784d5)));
    assert_eq!(alpha.icon, Some(WorkspaceIcon::Symbol("rocket".into())));
    assert_eq!(d.core.workspace().unwrap().name, "B", "the active workspace stays");

    d.send(update_workspace(2, "C", Some(IconChoice::Upload(vec![1, 2, 3]))));
    assert!(matches!(&d.core.settings.workspaces[2].icon, Some(WorkspaceIcon::Image(id)) if id.ends_with(".png")));

    d.send(Command::DeleteWorkspace(0));
    assert_eq!(workspace_names(&d), ["B", "C"]);
    assert_eq!(d.core.workspace().unwrap().name, "B");
    assert_eq!(d.core.repo_path, Some(canonical(&t.workdir())), "deleting another workspace keeps the repo open");
}

#[test]
fn several_accounts_of_one_kind_coexist_and_disconnect_alone() {
    use crate::forge::{ForgeAccount, ForgeKind};
    let gitea = |host: &str| ForgeAccount {
        kind: ForgeKind::Gitea,
        url: Some(format!("https://{host}")),
        login: "squirken-test".into(),
    };
    let mut s = settings(&[("W", &[])]);
    s.add_forge(gitea("one.invalid"));
    s.add_forge(gitea("two.invalid"));
    let mut d = Driver::new(s);
    assert_eq!(d.core.forges.len(), 2);

    let first = gitea("one.invalid").id();
    d.send(Command::DisconnectForge(first.clone()));
    assert!(d.core.forge(&first).is_none());
    assert_eq!(d.core.forges.len(), 1);
    assert_eq!(d.core.settings.forge_accounts, vec![gitea("two.invalid")]);

    // Searching a gone account says so instead of running anything.
    let events = d.send(Command::ForgeSearch { account: first, query: String::new() });
    assert_eq!(notices(&events, NoticeKind::Error), ["Connect an account in Settings first."]);
}

#[test]
fn azure_devops_needs_an_organization_and_a_token() {
    use crate::forge::ForgeKind;
    let mut d = Driver::new(settings(&[("W", &[])]));
    for (url, token) in [(None, "pat"), (Some("  "), "pat"), (Some("my-org"), "  ")] {
        let events = d.send(Command::ConnectForge {
            kind: ForgeKind::AzureDevOps,
            url: url.map(String::from),
            token: token.into(),
        });
        assert_eq!(notices(&events, NoticeKind::Error), ["Enter both an Azure DevOps organization and a token."]);
        assert!(!d.core.forge_connecting);
    }
}

#[test]
fn pull_requests_follow_the_account_of_the_repository_s_remote() {
    use crate::forge::{ForgeAccount, ForgeKind, RepoSlug};
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.repo.remote("origin", "https://git.squirken.invalid/acme/app.git").unwrap();
    let account = ForgeAccount {
        kind: ForgeKind::Gitea,
        url: Some("https://git.squirken.invalid".into()),
        login: "squirken-test".into(),
    };
    let mut s = settings(&[("W", &[])]);
    s.add_forge(account.clone());
    let mut d = Driver::new(s);
    // Linked on open but listed only once asked; with no token in the keychain, said then.
    no_errors(&d.open(&t));
    let events = d.send(Command::RefreshPulls { closed: false });
    assert_eq!(
        notices(&events, NoticeKind::Error),
        ["No token for git.squirken.invalid · squirken-test — reconnect it in Settings."]
    );
    let pulls = d.core.pulls.as_ref().expect("linked");
    assert_eq!(pulls.slug, RepoSlug { owner: "acme".into(), name: "app".into() });
    assert_eq!((pulls.remote.as_str(), pulls.is_loading()), ("origin", false));

    // Open and closed ones listed together: still loading until both are back.
    d.core.state.pulls.as_mut().unwrap().listings = 2;
    let listed = |closed| Finished::PullsListed { generation: d.core.internal.forge_gen, closed, seq: 0, result: Ok(vec![]) };
    let (open, closed) = (listed(false), listed(true));
    d.core.update(CoreMsg::from(open));
    assert!(d.core.pulls.as_ref().unwrap().is_loading());
    d.core.update(CoreMsg::from(closed));
    assert!(!d.core.pulls.as_ref().unwrap().is_loading());

    // Without the account, the repository has no pull requests to act on.
    let rev = d.core.pulls_rev;
    d.send(Command::DisconnectForge(account.id()));
    assert!(d.core.pulls.is_none());
    assert!(d.core.pulls_rev > rev);
    let events = d.send(Command::CommentPull { number: 1, body: "Hi".into() });
    assert_eq!(notices(&events, NoticeKind::Error), ["This repository's remote is on no connected account."]);
    // A refresh stays quiet about it.
    no_errors(&d.send(Command::Refresh));
}

#[test]
fn a_stale_pull_request_listing_is_dropped() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let pull = crate::pulls::PullRequest {
        number: 1,
        title: "Old".into(),
        author: "dana".into(),
        state: crate::pulls::PullState::Open,
        source: "a".into(),
        target: "main".into(),
        url: String::new(),
        updated: 0,
    };
    let rev = d.core.pulls_rev;
    let stale = Finished::PullsListed { generation: d.core.internal.forge_gen + 1, closed: false, seq: 0, result: Ok(vec![pull]) };
    d.core.update(CoreMsg::from(stale));
    assert!(d.core.pulls.is_none());
    assert_eq!(d.core.pulls_rev, rev);
}

#[test]
fn a_listing_overtaken_by_a_newer_one_is_dropped() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.repo.remote("origin", "https://github.com/acme/app.git").unwrap();
    let mut s = settings(&[("W", &[])]);
    s.add_forge(crate::forge::ForgeAccount { kind: crate::forge::ForgeKind::GitHub, url: None, login: "squirken-test".into() });
    let mut d = Driver::new(s);
    d.open(&t);
    let generation = d.core.internal.forge_gen;
    d.core.state.pulls.as_mut().unwrap().listings = 2;
    d.core.internal.pulls_seq = [2, 0];
    let pull = crate::pulls::PullRequest {
        number: 1,
        title: "Old".into(),
        author: "dana".into(),
        state: crate::pulls::PullState::Open,
        source: "a".into(),
        target: "main".into(),
        url: String::new(),
        updated: 0,
    };
    // The first one asked lands last: still counted as done, but its list is not shown.
    d.core.update(CoreMsg::from(Finished::PullsListed { generation, closed: false, seq: 2, result: Ok(vec![]) }));
    d.core.update(CoreMsg::from(Finished::PullsListed { generation, closed: false, seq: 1, result: Ok(vec![pull]) }));
    let pulls = d.core.pulls.as_ref().unwrap();
    assert!(pulls.open.is_empty());
    assert!(!pulls.is_loading());

    d.core.state.actions.as_mut().unwrap().listings = 1;
    d.core.internal.runs_seq = 2;
    let update = d.core.update(CoreMsg::from(Finished::RunsListed { generation, seq: 1, result: Err("boom".into()) }));
    assert!(notices(&update.events, NoticeKind::Error).is_empty());
    assert!(!d.core.actions.as_ref().unwrap().is_loading());
}

#[test]
fn a_plain_http_server_is_refused_before_its_token_is_sent() {
    let mut d = Driver::new(settings(&[("W", &[])]));
    let events = d.send(Command::ConnectForge {
        kind: crate::forge::ForgeKind::Gitea,
        url: Some("http://git.example.com".into()),
        token: "secret".into(),
    });
    assert_eq!(
        notices(&events, NoticeKind::Error),
        ["Use an https:// address for http://git.example.com: the token would travel unencrypted."]
    );
    assert!(!d.core.forge_connecting);
}

/// A workflow named `name` (run by hand when it has `inputs`).
fn workflow(name: &str, inputs: Option<Vec<crate::actions::WorkflowInput>>) -> crate::actions::Workflow {
    crate::actions::Workflow {
        id: format!("{name}.yml"),
        name: name.into(),
        key: format!("{name}.yml"),
        dispatchable: inputs.is_some(),
        inputs: inputs.unwrap_or_default(),
    }
}

#[test]
fn actions_follow_the_pull_requests_account_and_check_a_run_before_starting_it() {
    use crate::actions::{InputKind, WorkflowInput};
    use crate::forge::{ForgeAccount, ForgeKind};
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.repo.remote("origin", "https://git.squirken.invalid/acme/app.git").unwrap();
    let account = ForgeAccount {
        kind: ForgeKind::Gitea,
        url: Some("https://git.squirken.invalid".into()),
        login: "squirken-test".into(),
    };
    let mut s = settings(&[("W", &[])]);
    s.add_forge(account.clone());
    let mut d = Driver::new(s);
    no_errors(&d.open(&t));
    let actions = d.core.actions.as_ref().expect("linked");
    assert!(actions.support.rerun_all && actions.support.cancel);

    // Workflows and runs listed together: still loading until both are back.
    d.core.state.actions.as_mut().unwrap().listings = 2;
    let env = WorkflowInput {
        name: "env".into(),
        description: String::new(),
        kind: InputKind::Choice(vec!["staging".into()]),
        default: String::new(),
        required: true,
    };
    let workflows = vec![workflow("ci", None), workflow("deploy", Some(vec![env]))];
    let generation = d.core.internal.forge_gen;
    d.core.update(CoreMsg::from(Finished::WorkflowsListed { generation, seq: 0, result: Ok(workflows) }));
    assert!(d.core.actions.as_ref().unwrap().is_loading());
    d.core.update(CoreMsg::from(Finished::RunsListed { generation, seq: 0, result: Ok(vec![]) }));
    assert!(!d.core.actions.as_ref().unwrap().is_loading());

    let dispatch = |workflow: &str, reference: &str, inputs: &[(&str, &str)]| Command::DispatchWorkflow {
        workflow: workflow.into(),
        reference: reference.into(),
        inputs: inputs.iter().map(|(k, v)| (k.to_string(), v.to_string())).collect(),
    };
    let events = d.send(dispatch("ci.yml", "main", &[]));
    assert_eq!(notices(&events, NoticeKind::Error), ["ci can't be run by hand."]);
    let events = d.send(dispatch("deploy.yml", "main", &[("env", " ")]));
    assert_eq!(notices(&events, NoticeKind::Error), ["Fill in env first."]);
    let events = d.send(dispatch("deploy.yml", "", &[("env", "staging")]));
    assert_eq!(notices(&events, NoticeKind::Error), ["Choose a branch or tag to run the workflow on."]);
    // Checked: then it needs the account's token.
    let events = d.send(dispatch("deploy.yml", "main", &[("env", "staging")]));
    assert_eq!(
        notices(&events, NoticeKind::Error),
        ["No token for git.squirken.invalid · squirken-test — reconnect it in Settings."]
    );

    // Without the account, the repository has no actions.
    let rev = d.core.actions_rev;
    d.send(Command::DisconnectForge(account.id()));
    assert!(d.core.actions.is_none());
    assert!(d.core.actions_rev > rev);
    no_errors(&d.send(Command::RefreshActions { workflows: true }));
}

#[test]
fn a_stale_workflow_listing_is_dropped() {
    use crate::forge::{ForgeAccount, ForgeKind};
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.repo.remote("origin", "https://github.com/acme/app.git").unwrap();
    let mut s = settings(&[("W", &[])]);
    s.add_forge(ForgeAccount { kind: ForgeKind::GitHub, url: None, login: "squirken-test".into() });
    let mut d = Driver::new(s);
    d.open(&t);
    let rev = d.core.actions_rev;
    let generation = d.core.internal.forge_gen + 1;
    d.core.update(CoreMsg::from(Finished::WorkflowsListed { generation, seq: 0, result: Ok(vec![workflow("ci", None)]) }));
    assert!(d.core.actions.as_ref().unwrap().workflows.is_empty());
    assert_eq!(d.core.actions_rev, rev);
}

#[test]
fn dropping_the_core_cancels_a_pending_credential_question() {
    let (core, _) = Core::with_settings(settings(&[("W", &[])]));
    let (tx, rx) = std::sync::mpsc::channel();
    let ask = crate::transfer::CredentialAsk::new_for_test(
        crate::git::remote::CredentialRequest::SshPassphrase { key: "/k".into() },
        tx,
    );
    let mut core = core;
    core.update(CoreMsg::from(Finished::Transfer(0, crate::transfer::TransferEvent::Credentials(ask))));
    drop(core);
    assert!(rx.recv().unwrap().is_none());
}

#[test]
fn area_revisions_move_only_with_their_lists() {
    let t = TestRepo::new();
    let c1 = t.commit_file("a", "1\n", "c1").to_string();
    t.commit_file("a", "1\n2\n", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    let (refs, status, details) = (d.core.refs_rev, d.core.status_rev, d.core.details_rev);
    d.open(&t);
    // A clean tree's status is the empty one already held: only refs moved.
    assert!(d.core.refs_rev > refs);
    assert_eq!(d.core.status_rev, status);

    // Going dirty reloads everything (the WIP row joins the graph)…
    let working_tree = || Command::RepoWatch(crate::watcher::WatchEvent::Changed(crate::watcher::RepoChange::WorkingTree));
    std::fs::write(t.path().join("new.txt"), "x").unwrap();
    d.send(working_tree());
    assert_eq!(d.core.status.unstaged.len(), 1);
    // …then a further working-tree change re-reads the status only.
    let (refs, status, details_before) = (d.core.refs_rev, d.core.status_rev, d.core.details_rev);
    std::fs::write(t.path().join("other.txt"), "y").unwrap();
    d.send(working_tree());
    assert_eq!(d.core.status.unstaged.len(), 2);
    assert!(d.core.status_rev > status);
    assert_eq!(d.core.refs_rev, refs);
    assert_eq!(d.core.details_rev, details_before);

    // Selecting a commit replaces the details only.
    let (refs, status) = (d.core.refs_rev, d.core.status_rev);
    d.send(Command::SelectCommit(c1));
    assert!(d.core.details_rev > details_before && d.core.details_rev > details);
    assert_eq!((d.core.refs_rev, d.core.status_rev), (refs, status));

    // A branch is a refs change.
    d.send(Command::CreateBranch { name: "topic".into(), target: None, checkout: false });
    assert!(d.core.refs_rev > refs);
}

#[test]
fn a_reload_reports_the_unchanged_graph_prefix() {
    let t = TestRepo::new();
    t.commit_file("a", "1\n", "c1");
    t.commit_file("a", "1\n2\n", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let rev = d.core.graph_rev;
    let rows = d.core.graph.nodes.len();

    // Nothing moved: the graph isn't even replaced (nothing to resend).
    let (refs, status) = (d.core.refs_rev, d.core.status_rev);
    d.send(Command::Refresh);
    assert_eq!(d.core.graph_rev, rev);
    assert_eq!((d.core.refs_rev, d.core.status_rev), (refs, status));

    // A label on the older commit: the newer row (whose parent stayed put)
    // is kept for a front end at `rev`…
    let c1 = t.repo.revparse_single("HEAD~1").unwrap().peel_to_commit().unwrap();
    t.repo.branch("side", &c1, false).unwrap();
    d.send(Command::Refresh);
    assert_eq!(d.core.graph_rev, rev + 1);
    assert!(d.core.refs_rev > refs);
    assert_eq!(rows, 2);
    assert_eq!(d.core.graph_changed_from(rev), 1);
    // …but one that missed a revision re-reads everything.
    assert_eq!(d.core.graph_changed_from(rev - 1), 0);

    // A new commit on top shifts every row: nothing is kept.
    t.commit_file("a", "1\n2\n3\n", "c3");
    d.send(Command::Refresh);
    assert_eq!(d.core.graph_changed_from(d.core.graph_rev - 1), 0);
}

#[test]
fn a_graph_compared_with_a_replaced_one_keeps_no_row() {
    let t = TestRepo::new();
    t.commit_file("a", "1\n", "c1");
    t.commit_file("a", "1\n2\n", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let (graph, rev) = d.core.graph_base();

    // Identical to the graph it was compared with: nothing moves.
    assert!(!d.core.state.set_graph(NewGraph::compare((*graph).clone(), &(graph.clone(), rev))));
    assert_eq!(d.core.graph_rev, rev);

    // Compared with an older revision (another page landed since): replaced, no row kept.
    assert!(d.core.state.set_graph(NewGraph::compare((*graph).clone(), &(graph.clone(), rev - 1))));
    assert_eq!(d.core.graph_rev, rev + 1);
    assert_eq!(d.core.graph_changed_from(rev), 0);
}

#[test]
fn load_more_rebuilds_the_graph_alone_and_keeps_the_loaded_rows() {
    let t = TestRepo::new();
    t.commit_file("a", "0", "c0");
    // More than a page of commits, cheaply: each one reuses HEAD's tree.
    {
        let repo = &t.repo;
        let sig = git2::Signature::new("T", "t@x", &git2::Time::new(1_800_000_000, 0)).unwrap();
        for i in 1..=PAGE + 4 {
            let head = repo.head().unwrap().peel_to_commit().unwrap();
            let when = git2::Signature::new("T", "t@x", &git2::Time::new(1_800_000_000 + i as i64, 0)).unwrap();
            repo.commit(Some("HEAD"), &when, &sig, &format!("c{i}"), &head.tree().unwrap(), &[&head]).unwrap();
        }
    }
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    assert_eq!(d.core.graph.nodes.len(), PAGE);
    assert!(d.core.graph.has_more);

    let (refs, status, rev) = (d.core.refs_rev, d.core.status_rev, d.core.graph_rev);
    let first: Vec<String> = d.core.graph.nodes.iter().map(|n| n.oid.clone()).collect();
    let events = d.send(Command::LoadMore);
    no_errors(&events);
    assert_eq!(d.core.graph.nodes.len(), PAGE + 5, "every commit loaded");
    assert!(!d.core.graph.has_more);
    // Only the graph moved: status and refs weren't re-read…
    assert_eq!((d.core.refs_rev, d.core.status_rev), (refs, status));
    assert_eq!(d.core.graph_rev, rev + 1);
    // …and the rows already loaded are unchanged, so only the page is
    // re-sent — plus the last row of the old page: its parent was past the
    // page (an edge off the bottom) and is now a loaded row.
    assert_eq!(d.core.graph_changed_from(rev), PAGE - 1);
    let kept: Vec<String> = d.core.graph.nodes[..PAGE].iter().map(|n| n.oid.clone()).collect();
    assert_eq!(kept, first);
}

#[test]
fn workspace_changes_are_read_only_while_shown() {
    let a = TestRepo::new();
    a.commit_file("a.txt", "one\n", "first");
    let b = TestRepo::new();
    b.commit_file("b.txt", "one\n", "first");
    std::fs::write(a.path().join("a.txt"), "one\ntwo\n").unwrap();

    let mut d = Driver::new(settings(&[("ws", &[a.path(), b.path()])]));
    assert!(d.core.changes.is_empty(), "not read until shown");

    let rev = d.core.changes_rev;
    no_errors(&d.send(Command::ShowWorkspaceChanges(true)));
    assert!(d.core.changes_rev > rev);
    let changes = |d: &Driver, p: &Path| (**d.core.changes.get(&canonical(p)).unwrap()).clone().unwrap();
    let files = changes(&d, a.path()).files;
    assert_eq!(files.len(), 1);
    assert_eq!((files[0].path.as_str(), files[0].staged, files[0].additions), ("a.txt", false, 1));
    assert!(changes(&d, b.path()).files.is_empty());

    // A refresh picks up edits in any repository, open or not.
    std::fs::write(b.path().join("b.txt"), "changed\n").unwrap();
    d.send(Command::RefreshSummaries);
    assert_eq!(changes(&d, b.path()).files.len(), 1);

    // Hidden: dropped, and no longer read.
    d.send(Command::ShowWorkspaceChanges(false));
    assert!(d.core.changes.is_empty());
    d.send(Command::RefreshSummaries);
    assert!(d.core.changes.is_empty());
}

#[test]
fn only_the_repos_whose_changes_moved_are_reread() {
    let a = TestRepo::new();
    a.commit_file("a.txt", "one\n", "first");
    let b = TestRepo::new();
    b.commit_file("b.txt", "one\n", "first");
    let mut d = Driver::new(settings(&[("ws", &[a.path(), b.path()])]));
    d.send(Command::ShowWorkspaceChanges(true));
    let rev = d.core.changes_rev;
    assert_eq!(d.core.changes_since(0).map(|p| p.len()), Some(2));

    std::fs::write(a.path().join("a.txt"), "two\n").unwrap();
    d.send(Command::RefreshSummaries);
    assert_eq!(d.core.changes_since(rev), Some(vec![canonical(a.path()).as_path()]));

    // A repository leaving the view: a front end that held it re-reads them all.
    let rev = d.core.changes_rev;
    d.send(Command::RemoveRepoFromWorkspace(canonical(b.path())));
    assert_eq!(d.core.changes_since(rev), None);
    assert_eq!(d.core.changes_since(d.core.changes_rev), Some(vec![]));
}

#[test]
fn an_unchanged_image_diff_is_not_resent() {
    let t = TestRepo::new();
    t.commit_file("i.png", "one", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    std::fs::write(t.path().join("i.png"), "two").unwrap();
    d.send(Command::PollWorkingTree);
    d.send(Command::ShowDiff(DiffRequest::Unstaged("i.png".into())));
    assert!(d.core.diff_image.is_some());
    let rev = d.core.diff_rev;
    d.send(Command::PollWorkingTree);
    assert_eq!(d.core.diff_rev, rev);
}

#[test]
fn a_failed_status_read_is_said_unless_it_was_a_poll() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    let failed = |d: &Driver, poll| Finished::WorkingTreePolled {
        generation: d.core.internal.repo_gen,
        seq: d.core.internal.status_seq,
        poll,
        result: Err(crate::git::GitError::Message("index locked".into())),
    };
    let update = d.core.update(CoreMsg::from(failed(&d, true)));
    assert!(notices(&update.events, NoticeKind::Error).is_empty());
    let update = d.core.update(CoreMsg::from(failed(&d, false)));
    assert_eq!(notices(&update.events, NoticeKind::Error), ["Couldn't read the working tree: index locked"]);
}

#[test]
fn stage_all_takes_new_files_even_when_they_look_like_a_move() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    t.commit_file("old.txt", "line1\nline2\nline3\nline4\nline5\n", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    // A file moved by hand (deleted + a near-identical new file), a plain new
    // file and one in a new folder: each is its own entry under its own path.
    std::fs::remove_file(t.path().join("old.txt")).unwrap();
    std::fs::write(t.path().join("moved.txt"), "line1\nline2\nline3\nline4\nline5\n").unwrap();
    std::fs::write(t.path().join("new.txt"), "n").unwrap();
    std::fs::create_dir(t.path().join("dir")).unwrap();
    std::fs::write(t.path().join("dir/x.txt"), "x").unwrap();
    d.send(Command::PollWorkingTree);
    let paths = |l: &[crate::git::status::StatusEntry]| l.iter().map(|e| e.path.clone()).collect::<Vec<_>>();
    assert_eq!(paths(&d.core.status.unstaged), ["dir/x.txt", "moved.txt", "new.txt", "old.txt"]);

    d.send(Command::StageAll);
    assert_eq!(paths(&d.core.status.staged), ["dir/x.txt", "moved.txt", "new.txt", "old.txt"]);
    assert!(d.core.status.unstaged.is_empty());

    d.send(Command::UnstageAll);
    assert!(d.core.status.staged.is_empty());
    assert_eq!(d.core.status.unstaged.len(), 4);
}

#[test]
fn the_last_open_request_wins_over_loads_still_in_flight() {
    let a = TestRepo::new();
    a.commit_file("a", "1", "a1");
    let b = TestRepo::new();
    b.commit_file("b", "1", "b1");
    let c = TestRepo::new();
    c.commit_file("c", "1", "c1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&a);

    // Two quick opens: the first lands last, but the second was asked last.
    let to_b = d.core.update(Command::OpenRepo(b.workdir()));
    let to_c = d.core.update(Command::OpenRepo(c.workdir()));
    d.settle(to_c);
    d.settle(to_b);
    assert_eq!(d.core.repo_path.as_deref().map(canonical), Some(canonical(c.path())));

    // A reload of the repo on screen landing after another was opened.
    let reload = d.core.update(Command::Refresh);
    let to_a = d.core.update(Command::OpenRepo(a.workdir()));
    // While A is pending, a reload targets A, not C.
    let again = d.core.update(Command::Refresh);
    d.settle(to_a);
    d.settle(again);
    d.settle(reload);
    assert_eq!(d.core.repo_path.as_deref().map(canonical), Some(canonical(a.path())));
    assert_eq!(d.core.graph.nodes[0].summary, "a1");
}

#[test]
fn a_late_diff_never_replaces_the_one_asked_for_last() {
    let t = TestRepo::new();
    t.commit_file("a", "1\n", "c1");
    t.commit_file("b", "1\n", "c2");
    std::fs::write(t.path().join("a"), "1\n2\n").unwrap();
    std::fs::write(t.path().join("b"), "1\n2\n").unwrap();
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    // Click A, then B; A's diff lands last.
    let show_a = d.core.update(Command::ShowDiff(DiffRequest::Unstaged("a".into())));
    let show_b = d.core.update(Command::ShowDiff(DiffRequest::Unstaged("b".into())));
    d.settle(show_b);
    d.settle(show_a);
    assert_eq!(d.core.diff_request, Some(DiffRequest::Unstaged("b".into())));
    assert_eq!(d.core.diff_file.as_ref().unwrap().display_path(), "b");

    // Closed while loading: the late diff doesn't reopen it.
    let show_a = d.core.update(Command::ShowDiff(DiffRequest::Unstaged("a".into())));
    d.send(Command::CloseDiff);
    d.settle(show_a);
    assert!(d.core.diff_request.is_none() && d.core.diff_file.is_none());

    // An editor loading for a file left meanwhile doesn't open.
    d.send(Command::ShowDiff(DiffRequest::Unstaged("a".into())));
    let edit = d.core.update(Command::StartEdit);
    d.send(Command::ShowDiff(DiffRequest::Unstaged("b".into())));
    d.settle(edit);
    assert!(d.core.edit.is_none());
}

#[test]
fn a_failed_watcher_is_a_notice_and_the_next_repo_watches_again() {
    let a = TestRepo::new();
    a.commit_file("a", "1", "a1");
    let b = TestRepo::new();
    b.commit_file("b", "1", "b1");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&a);

    let events = d.send(Command::RepoWatch(crate::watcher::WatchEvent::Failed("boom".into())));
    assert_eq!(notices(&events, NoticeKind::Info), ["Live refresh unavailable (boom) — polling instead"]);
    assert!(d.core.busy.is_none());
    assert!(!d.core.watcher_ok);
    d.send(Command::Refresh);
    assert!(!d.core.watcher_ok, "same repo: still polling");
    d.open(&b);
    assert!(d.core.watcher_ok);
}

#[test]
fn staging_rereads_the_status_alone() {
    let t = TestRepo::new();
    t.commit_file("a", "1", "c1");
    std::fs::write(t.path().join("a"), "2").unwrap();
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    d.send(Command::ShowDiff(DiffRequest::Unstaged("a".into())));

    let (graph, refs, status) = (d.core.graph_rev, d.core.refs_rev, d.core.status_rev);
    no_errors(&d.send(Command::StageFile("a".into())));
    assert_eq!(d.core.status.staged.len(), 1);
    assert!(d.core.status_rev > status);
    assert_eq!((d.core.graph_rev, d.core.refs_rev), (graph, refs));
    // The diff on screen followed the file to its staged side.
    assert_eq!(d.core.diff_request, Some(DiffRequest::Staged("a".into())));

    // Discarding the last change cleans the tree: the WIP row goes too.
    d.send(Command::UnstageFile("a".into()));
    d.send(Command::DiscardFile("a".into()));
    assert!(d.core.status.is_clean());
    assert!(!d.core.graph.nodes.iter().any(|n| n.is_wip));
}

#[test]
fn a_selected_commit_that_left_the_graph_is_deselected() {
    let t = TestRepo::new();
    t.commit_file("a", "1\n", "c1");
    let c2 = t.commit_file("a", "1\n2\n", "c2").to_string();
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);
    d.send(Command::SelectCommit(c2.clone()));
    assert!(d.core.commit_details.is_some());

    // Amended from elsewhere: c2 is gone.
    d.send(Command::SetAmend(true));
    d.send(Command::Commit("c2, amended".into()));
    assert!(!d.core.graph.nodes.iter().any(|n| n.oid == c2));
    assert_eq!(d.core.selection, Selection::None);
    assert!(d.core.commit_details.is_none() && d.core.diff_request.is_none());
}

#[test]
fn busy_lines_belong_to_their_own_op() {
    let a = TestRepo::new();
    a.commit_file("a", "1", "a1");
    let b = TestRepo::new();
    b.commit_file("b", "1", "b1");
    let mut d = Driver::new(settings(&[("W", &[a.path()])]));

    // A bulk fetch doesn't wipe a scan's line.
    let dir = tempfile::tempdir().unwrap();
    let scan = d.core.update(Command::ScanFolder { root: dir.path().to_path_buf(), deep: false });
    let busy = d.core.busy.clone();
    assert!(busy.is_some());
    let fetch = d.core.update(Command::FetchAll);
    assert_eq!(d.core.busy, busy);
    d.settle(fetch);
    d.settle(scan);
    assert!(d.core.busy.is_none());

    // A cloned repo's open, overtaken by another open: its line goes with it.
    let cloned = d.core.update(CoreMsg::from(Finished::Transfer(0, crate::transfer::TransferEvent::Done(Ok(
        crate::transfer::TransferDone::Cloned(a.workdir()),
    )))));
    assert_eq!(d.core.busy.as_deref(), Some("Opening cloned repository…"));
    d.send(Command::OpenRepo(b.workdir()));
    d.settle(cloned);
    assert!(d.core.busy.is_none());
    assert_eq!(d.core.repo_path.as_deref().map(canonical), Some(canonical(b.path())));
}

#[test]
fn a_transfer_ending_closes_its_unanswered_credentials_prompt() {
    let (mut core, _) = Core::with_settings(settings(&[("W", &[])]));
    let ask = |tx| {
        crate::transfer::CredentialAsk::new_for_test(
            crate::git::remote::CredentialRequest::SshPassphrase { key: "/k".into() },
            tx,
        )
    };
    let closed = |u: &Update| u.events.iter().any(|e| matches!(e, Event::PromptClosed(PromptKind::Credentials)));
    let (tx1, rx1) = std::sync::mpsc::channel();
    let first = core.update(CoreMsg::from(Finished::Transfer(0, crate::transfer::TransferEvent::Credentials(ask(tx1)))));
    assert!(!closed(&first));
    // Asked again: the first question is cancelled and its prompt closed.
    let (tx2, _rx2) = std::sync::mpsc::channel();
    let second = core.update(CoreMsg::from(Finished::Transfer(0, crate::transfer::TransferEvent::Credentials(ask(tx2)))));
    assert!(rx1.recv().unwrap().is_none());
    assert!(closed(&second));
    assert!(second.events.iter().any(|e| matches!(e, Event::Prompt(Prompt::Credentials(_)))));
    // The transport gave up: the open prompt closes.
    let done = core.update(CoreMsg::from(Finished::Transfer(0, crate::transfer::TransferEvent::Done(Err(
        crate::git::GitError::Message("nope".into()),
    )))));
    assert!(closed(&done));
}

#[test]
fn stale_commit_details_errors_are_dropped() {
    let (mut core, _) = Core::with_settings(settings(&[("W", &[])]));
    let update = core.update(CoreMsg::from(Finished::CommitDetailsLoaded(
        "abc".into(),
        Err(crate::git::GitError::Message("gone".into())),
    )));
    assert!(notices(&update.events, NoticeKind::Error).is_empty());
}

#[test]
fn bulk_tallies_have_a_singular_form() {
    let a = TestRepo::new();
    a.commit_file("a", "1", "a1");
    let mut d = Driver::new(settings(&[("W", &[a.path()])]));
    // No remote: the one fetch fails.
    let events = d.send(Command::FetchAll);
    let errors = notices(&events, NoticeKind::Error);
    assert!(errors.iter().any(|e| e.starts_with("Fetched 0 of 1 repository — ")), "{errors:?}");
}

#[test]
fn the_file_browser_lists_reads_and_follows_its_source() {
    use crate::git::tree::{FileContent, TreeSource};
    let t = TestRepo::new();
    let c1 = t.commit_file("src/main.rs", "fn main() {}\n", "c1");
    t.commit_file("README.md", "hi\n", "c2");
    let mut d = Driver::new(settings(&[("W", &[])]));
    d.open(&t);

    let events = d.send(Command::BrowseFiles(Some(TreeSource::WorkingTree)));
    no_errors(&events);
    assert!(events.iter().any(|e| matches!(e, Event::Navigate(View::Files))));
    assert_eq!(*d.core.files.as_ref().unwrap().paths, ["README.md", "src/main.rs"]);

    no_errors(&d.send(Command::OpenFile("src/main.rs".into())));
    let open = d.core.files.as_ref().unwrap().open.clone().unwrap();
    assert_eq!(open.content, FileContent::Text("fn main() {}\n".into()));
    assert!(open.spans.is_some());

    // An older commit: the open file is re-read there, a file absent there closes.
    no_errors(&d.send(Command::OpenFile("README.md".into())));
    d.send(Command::BrowseFiles(Some(TreeSource::Commit(c1.to_string()))));
    let files = d.core.files.as_ref().unwrap();
    assert_eq!(*files.paths, ["src/main.rs"]);
    assert!(files.open.is_none());

    // A read still in flight when the browser closes is dropped.
    let read = d.core.update(Command::OpenFile("src/main.rs".into()));
    let rev = d.core.file_rev;
    d.send(Command::BrowseFiles(None));
    d.settle(read);
    assert!(d.core.files.is_none());
    assert_eq!(d.core.file_rev, rev + 1);
}

fn release(version: &str, archive: bool) -> crate::update::Release {
    crate::update::Release {
        version: version.into(),
        notes: String::new(),
        page_url: "https://example.test".into(),
        archive: archive.then(|| crate::update::Asset { name: "a.zip".into(), url: "u".into(), digest: None }),
    }
}

#[test]
fn a_newer_release_with_this_systems_file_is_offered() {
    let (mut core, _) = Core::with_settings(settings(&[]));
    let result = Ok(release("999.0.0", true));
    let update = core.update(Finished::UpdateChecked { interactive: false, result });
    assert_eq!(core.update, UpdateState::Available);
    assert_eq!(core.update_release.as_ref().map(|r| r.version.as_str()), Some("999.0.0"));
    assert!(update.events.iter().any(|e| matches!(e, Event::UpdateAvailable)));
}

#[test]
fn an_older_release_is_not_offered() {
    let (mut core, _) = Core::with_settings(settings(&[]));
    core.update(Finished::UpdateChecked { interactive: true, result: Ok(release("0.0.0", true)) });
    assert_eq!(core.update, UpdateState::UpToDate);
    assert!(core.update_release.is_none());
}

#[test]
fn a_check_landing_during_an_install_is_dropped() {
    let (mut core, _) = Core::with_settings(settings(&[]));
    core.update(Finished::UpdateInstall(crate::update::InstallEvent::Progress(0.5)));
    core.update(Finished::UpdateChecked { interactive: true, result: Ok(release("999.0.0", true)) });
    assert_eq!(core.update, UpdateState::Downloading(0.5));
}

#[test]
fn only_an_interactive_check_reports_its_failure() {
    let (mut core, _) = Core::with_settings(settings(&[]));
    core.update(Finished::UpdateChecked { interactive: false, result: Err("offline".into()) });
    assert_eq!(core.update, UpdateState::Idle);
    core.update(Finished::UpdateChecked { interactive: true, result: Err("offline".into()) });
    assert_eq!(core.update, UpdateState::Failed("offline".into()));
}

#[test]
fn a_finished_install_asks_to_relaunch() {
    let (mut core, _) = Core::with_settings(settings(&[]));
    core.update(Finished::UpdateInstall(crate::update::InstallEvent::Progress(0.5)));
    assert_eq!(core.update, UpdateState::Downloading(0.5));
    let update = core.update(Finished::UpdateInstall(crate::update::InstallEvent::Done(Ok(()))));
    assert!(update.events.iter().any(|e| matches!(e, Event::Relaunch)));
}
