//! `Core::update`'s handlers: commands from the front end, then completions of background work.

use std::sync::Arc;

use crate::forge::{ForgeAccount, ForgeKind, RepoEntry};
use crate::git::branch::SwitchOutcome;
use crate::git::merge::{Applied, MergeOutcome, Operation};
use crate::git::rebase::RebaseRun;
use crate::git::stash::AutoStashOutcome;
use crate::git;
use crate::settings::{Workspace, WorkspaceIcon};
use crate::transfer;
use crate::update::{self, InstallEvent};
use crate::watcher::{RepoChange, WatchEvent};

use super::command::{AfterOp, AutoStashTarget, Command, ComposerEdit, ConflictOp, Finished, Event, IconChoice, Prompt};
use super::ops::{create_branch, write_guard};
use super::state::{
    BulkKind, DiffRequest, EditSession, FileBrowser, ForgeConn, Selection, UpdateState, View,
    repo_display_name,
};
use super::{Core, Effect, PAGE, load};

impl Core {
    pub(super) fn command(&mut self, command: Command) {
        match command {
            // --- repository lifecycle ------------------------------------
            Command::OpenRepo(path) => {
                self.emit(Event::Navigate(View::History));
                self.open_repo(path);
            }
            Command::Refresh => {
                self.reload();
                self.refresh_summaries();
            }
            Command::WindowFocused(focused) => {
                let regained = focused && !self.state.window_focused;
                self.state.window_focused = focused;
                // Back from an editor or terminal: commits, branch switches and
                // edits may all have happened — reload everything.
                if regained && (self.state.repo_path.is_some() || self.state.changes_shown) {
                    self.reload();
                    self.refresh_summaries();
                }
            }
            Command::RepoWatch(event) => match event {
                WatchEvent::Changed(RepoChange::WorkingTree) => self.command(Command::PollWorkingTree),
                // Commits, checkouts, fetches from elsewhere: the graph moved.
                // Only the open repo is watched, and its reload re-summarizes it.
                WatchEvent::Changed(RepoChange::Refs) => self.reload(),
                WatchEvent::Failed(reason) => {
                    // Until another repository opens (`repo_loaded` resets it).
                    self.state.watcher_ok = false;
                    self.notify_info(format!("Live refresh unavailable ({reason}) — polling instead"));
                }
            },
            Command::PollWorkingTree => {
                let Some(path) = self.open_path() else { return };
                if self.internal.polling {
                    return;
                }
                self.internal.polling = true;
                self.read_status(path, true);
            }

            // --- workspaces -----------------------------------------------
            Command::SelectWorkspace(index) => {
                if index >= self.state.settings.workspaces.len() {
                    return;
                }
                let changed = index != self.state.settings.active_workspace;
                if changed {
                    self.state.settings.active_workspace = index;
                    self.save_settings();
                    self.state.summaries.clear();
                    self.state.clear_changes();
                    let keep = self
                        .state
                        .repo_path
                        .as_deref()
                        .is_some_and(|p| self.state.workspace().is_some_and(|ws| ws.contains(p)));
                    if !keep {
                        self.close_repo();
                    }
                    self.refresh_identity();
                }
                self.emit(Event::WorkspaceSelected { changed });
                self.emit(Event::Navigate(View::Overview));
                self.refresh_summaries();
            }
            Command::EnterWorkspace { index, repo } => {
                if index >= self.state.settings.workspaces.len() {
                    return;
                }
                self.command(Command::SelectWorkspace(index));
                let Some(path) = repo.or_else(|| self.state.settings.last_repo_in_active()) else { return };
                // Kept open across the switch (it is in both workspaces): no reload.
                if self.state.repo_path.as_ref() == Some(&path) {
                    self.emit(Event::Navigate(View::History));
                } else {
                    self.command(Command::OpenRepo(path));
                }
            }
            Command::CreateWorkspace(name) => {
                let name = name.trim().to_string();
                if name.is_empty() {
                    return;
                }
                self.state.settings.workspaces.push(Workspace::new(name));
                let index = self.state.settings.workspaces.len() - 1;
                self.command(Command::SelectWorkspace(index));
            }
            Command::MoveWorkspace { from, to } => {
                let workspaces = &mut self.state.settings.workspaces;
                if from == to || from >= workspaces.len() || to >= workspaces.len() {
                    return;
                }
                let moved = workspaces.remove(from);
                workspaces.insert(to, moved);
                let active = &mut self.state.settings.active_workspace;
                *active = match *active {
                    a if a == from => to,
                    a if from < a && a <= to => a - 1,
                    a if to <= a && a < from => a + 1,
                    a => a,
                };
                self.save_settings();
            }
            Command::UpdateWorkspace { index, name, identity, color, icon } => {
                let name = name.trim().to_string();
                if name.is_empty() || index >= self.state.settings.workspaces.len() {
                    return;
                }
                let icon = match icon {
                    None => None,
                    Some(IconChoice::Symbol(symbol)) => Some(WorkspaceIcon::Symbol(symbol)),
                    Some(IconChoice::Image(id)) => Some(WorkspaceIcon::Image(id)),
                    Some(IconChoice::Upload(png)) => match self.state.settings.save_icon(&png) {
                        Ok(id) => Some(WorkspaceIcon::Image(id)),
                        Err(e) => return self.notify_error(format!("Couldn't save the workspace icon: {e}")),
                    },
                };
                let ws = &mut self.state.settings.workspaces[index];
                ws.name = name;
                ws.identity = identity;
                ws.color = color;
                ws.icon = icon;
                self.save_settings();
                self.state.settings.prune_icons();
                if index == self.state.settings.active_workspace {
                    self.refresh_identity();
                }
            }
            Command::DeleteWorkspace(index) => {
                let settings = &mut self.state.settings;
                if settings.workspaces.len() <= 1 || index >= settings.workspaces.len() {
                    return;
                }
                settings.workspaces.remove(index);
                if index == settings.active_workspace {
                    // An index no workspace has, so SelectWorkspace sees a change and resets workspace state.
                    settings.active_workspace = usize::MAX;
                    self.command(Command::SelectWorkspace(0));
                } else {
                    if index < settings.active_workspace {
                        settings.active_workspace -= 1;
                    }
                    self.save_settings();
                }
                self.state.settings.prune_icons();
            }
            Command::RemoveRepoFromWorkspace(path) => {
                if let Some(ws) = self.state.settings.active_mut() {
                    ws.repos.retain(|p| p != &path);
                }
                self.save_settings();
                self.state.summaries.remove(&path);
                self.state.remove_changes(&path);
                if self.state.repo_path.as_deref() == Some(path.as_path()) {
                    self.close_repo();
                }
            }
            Command::ScanFolder { root, deep } => {
                self.state.busy = Some(format!("Scanning {}…", root.display()));
                let depth = if deep { git::summary::DEEP_SCAN_DEPTH } else { git::summary::SCAN_DEPTH };
                self.blocking(move || Finished::ScanDone(git::summary::scan(&root, depth)));
            }
            Command::RefreshSummaries => self.refresh_summaries(),
            Command::ShowWorkspaceChanges(shown) => {
                let was = std::mem::replace(&mut self.state.changes_shown, shown);
                if shown {
                    self.refresh_summaries();
                } else if was {
                    self.state.clear_changes();
                }
            }
            Command::FetchAll => self.start_bulk(BulkKind::Fetch),
            Command::PullAll => self.start_bulk(BulkKind::Pull),

            // --- graph ----------------------------------------------------
            Command::LoadMore => {
                if self.state.graph.has_more {
                    self.state.graph_limit += PAGE;
                    self.load_graph_page();
                }
            }
            Command::SelectCommit(oid) => {
                // A diff from another commit (or the working tree) is stale now;
                // the drawer re-opens on this commit's first file once loaded.
                if self.state.selection != Selection::Commit(oid.clone()) {
                    self.clear_diff();
                    self.state.set_details(None);
                }
                self.state.selection = Selection::Commit(oid.clone());
                self.emit(Event::Navigate(View::History));
                let Some(path) = self.open_path() else { return };
                self.blocking(move || {
                    let result = git::repo::open(&path).and_then(|repo| git::commit::details(&repo, &oid));
                    Finished::CommitDetailsLoaded(oid, result)
                });
            }
            Command::SelectWorkingTree => {
                // The uncommitted-changes row opens the dedicated changes view.
                self.state.selection = Selection::WorkingTree;
                self.state.set_details(None);
                self.clear_diff();
                self.emit(Event::Navigate(View::Changes));
            }
            Command::CloseDrawer => {
                self.state.selection = Selection::None;
                self.state.set_details(None);
                self.clear_diff();
            }
            Command::CheckoutCommit(oid) => {
                let Some(path) = self.open_path() else { return };
                self.state.busy = Some("Checking out commit…".into());
                let generation = self.internal.repo_gen;
                self.blocking(move || {
                    let result =
                        git::repo::open(&path).and_then(|repo| git::branch::checkout_commit(&repo, &oid));
                    Finished::CheckoutCommitAttempted(generation, result, oid)
                });
            }
            Command::SetBranchesHidden { refs, hidden } => self.update_ref_filter(|f| {
                for r in refs {
                    if hidden {
                        f.hidden.insert(r);
                    } else {
                        f.hidden.remove(&r);
                    }
                }
            }),
            Command::ToggleSolo(r) => self.update_ref_filter(|f| {
                if !f.solo.remove(&r) {
                    f.solo.insert(r);
                }
            }),
            Command::ClearRefFilter => self.update_ref_filter(|f| *f = Default::default()),

            // --- branches & tags ------------------------------------------
            Command::SwitchBranch(name) => {
                let Some(path) = self.open_path() else { return };
                self.state.busy = Some(format!("Switching to {name}…"));
                let generation = self.internal.repo_gen;
                self.blocking(move || {
                    let result = git::repo::open(&path).and_then(|repo| git::branch::switch(&repo, &name));
                    Finished::SwitchAttempted(generation, name, result)
                });
            }
            Command::CheckoutRemote(name) => {
                let Some(path) = self.open_path() else { return };
                self.state.busy = Some(format!("Checking out {name}…"));
                let generation = self.internal.repo_gen;
                self.blocking(move || {
                    let result = git::repo::open(&path).and_then(|repo| git::branch::checkout_remote(&repo, &name));
                    // Thread the *local* branch name through SwitchAttempted so
                    // the auto-stash flow targets the branch we actually created.
                    match result {
                        Ok((local, outcome)) => Finished::SwitchAttempted(generation, local, Ok(outcome)),
                        Err(e) => Finished::SwitchAttempted(generation, name, Err(e)),
                    }
                });
            }
            Command::AutoStash(target) => {
                let Some(path) = self.open_path() else { return };
                if !self.answers_open_repo() {
                    return;
                }
                match target {
                    AutoStashTarget::Branch(branch) => {
                        self.state.busy = Some(format!("Stashing & switching to {branch}…"));
                        self.blocking(move || Finished::AutoStashDone(git::stash::switch_autostash(&path, &branch)));
                    }
                    AutoStashTarget::Commit(oid) => {
                        self.state.busy = Some("Stashing & checking out…".into());
                        self.blocking(move || {
                            Finished::AutoStashDone(git::stash::checkout_commit_autostash(&path, &oid))
                        });
                    }
                }
            }
            Command::CreateBranch { name, target, checkout: false } => {
                let done = Some(format!("Created branch {name}"));
                self.git_op(done, move |repo| create_branch(repo, &name, target.as_deref()));
            }
            Command::CreateBranch { name, target, checkout: true } => {
                let Some(path) = self.open_path() else { return };
                let name = name.trim().to_string();
                self.state.busy = Some(format!("Switching to {name}…"));
                let generation = self.internal.repo_gen;
                self.blocking(move || {
                    let result = git::repo::open(&path).and_then(|repo| {
                        create_branch(&repo, &name, target.as_deref())?;
                        git::branch::switch(&repo, &name)
                    });
                    Finished::BranchCreated(generation, name, result)
                });
            }
            Command::DeleteBranch(name) => {
                let done = Some(format!("Deleted branch {name}"));
                self.git_op(done, move |repo| git::branch::delete(repo, &name));
            }
            Command::CreateTag { name, rev } => {
                let rev = rev.unwrap_or_else(|| "HEAD".to_string());
                let done = Some(format!("Created tag {name}"));
                self.git_op(done, move |repo| git::tag::create(repo, &name, &rev));
            }
            Command::DeleteTag(name) => {
                let done = Some(format!("Deleted tag {name}"));
                self.git_op(done, move |repo| git::tag::delete(repo, &name));
            }

            // --- history rewriting ----------------------------------------
            Command::CherryPick(oid) => self.conflict_op(ConflictOp::CherryPick(oid), false),
            Command::CherryPickCommits(oids) => self.conflict_op(ConflictOp::CherryPickCommits(oids), false),
            Command::RevertCommit(oid) => self.conflict_op(ConflictOp::Revert(oid), false),
            Command::ResetTo { oid, mode } => {
                let done = Some(format!("Reset ({}) to {}", mode.label(), git::short_hex(&oid)));
                self.git_op(done, move |repo| git::pick::reset(repo, &oid, mode));
            }
            Command::PlanRebase(oid) => {
                let Some(path) = self.open_path() else { return };
                let generation = self.internal.repo_gen;
                self.blocking(move || {
                    let repo = match git::repo::open(&path) {
                        Ok(repo) => repo,
                        Err(e) => return Finished::RebasePlanned(generation, Err(e)),
                    };
                    let fast_forward = {
                        let _writing = write_guard();
                        git::rebase::fast_forward(&repo, &oid)
                    };
                    match fast_forward {
                        Ok(None) => Finished::RebasePlanned(generation, git::rebase::plan(&repo, &oid)),
                        Ok(Some(to)) => Finished::GitOpDone(Some(format!("Fast-forwarded to {to}")), AfterOp::Reload, Ok(())),
                        Err(e) => Finished::RebasePlanned(generation, Err(e)),
                    }
                });
            }
            Command::PlanSquash(oids) => {
                let Some(path) = self.open_path() else { return };
                let generation = self.internal.repo_gen;
                self.blocking(move || {
                    let plan = git::repo::open(&path).and_then(|repo| git::rebase::squash_plan(&repo, &oids));
                    Finished::RebasePlanned(generation, plan)
                });
            }
            Command::RebaseSetAction(i, action) => {
                if let Some(step) = self.state.rebase.as_mut().and_then(|r| r.steps.get_mut(i)) {
                    step.action = action;
                }
            }
            Command::RebaseMove(i, delta) => {
                if let Some(plan) = &mut self.state.rebase {
                    let j = i as i64 + delta as i64;
                    if i < plan.steps.len() && (0..plan.steps.len() as i64).contains(&j) {
                        plan.steps.swap(i, j as usize);
                    }
                }
            }
            Command::RunRebase { autostash } => {
                if self.answers_open_repo() {
                    self.conflict_op(ConflictOp::Rebase { autostash }, false);
                }
            }
            Command::CancelRebase => {
                if !self.state.rebase_running {
                    self.state.rebase = None;
                }
            }

            // --- stashes --------------------------------------------------
            Command::SaveStash { message, picked } => {
                // Only paths still changed count (the tree may have moved on).
                let all = self.state.stashable_paths();
                let picked: Vec<String> =
                    all.iter().map(|(p, _)| p.clone()).filter(|p| picked.contains(p)).collect();
                if picked.is_empty() {
                    return;
                }
                // Everything ticked is a plain full stash.
                let paths = (picked.len() < all.len()).then_some(picked);
                self.state.busy = Some("Stashing…".into());
                self.path_op(Some("Changes stashed".into()), move |path| {
                    git::stash::save(path, &message, paths.as_deref())
                });
            }
            Command::ApplyStash { index, oid, pop } => {
                self.conflict_op(ConflictOp::ApplyStash { index, oid, pop }, false);
            }
            Command::DropStash { index, oid } => {
                let done = Some(format!("Dropped stash@{{{index}}}"));
                self.path_op(done, move |path| git::stash::drop(path, index, &oid));
            }

            // --- worktrees ------------------------------------------------
            Command::CreateWorktree { path, branch, new_from, open } => {
                let Some(repo_path) = self.open_path() else { return };
                let generation = self.internal.repo_gen;
                self.state.busy = Some("Creating worktree…".into());
                self.blocking(move || {
                    let _writing = write_guard();
                    let result = git::repo::open(&repo_path)
                        .and_then(|repo| git::worktrees::add(&repo, &path, &branch, new_from.as_deref()));
                    Finished::WorktreeCreated { generation, path, open, result }
                });
            }
            Command::RemoveWorktree { name, force } => {
                let done = Some(format!("Removed worktree {name}"));
                self.git_op(done, move |repo| git::worktrees::remove(repo, &name, force));
            }
            Command::PruneWorktrees => {
                let done = Some("Pruned missing worktrees".into());
                self.git_op(done, git::worktrees::prune);
            }

            // --- merging & conflicts --------------------------------------
            Command::MergeInto(rev) => self.conflict_op(ConflictOp::Merge(rev), false),
            Command::ResolveConflicts(op) => {
                if self.answers_open_repo() {
                    self.conflict_op(op, true);
                }
            }
            Command::Abort => {
                let done = match self.state.ongoing.as_ref().map(|o| &o.op) {
                    Some(Operation::Merge) => "Merge aborted",
                    Some(Operation::CherryPick | Operation::Rebase { picks: true, .. }) => "Cherry-pick aborted",
                    Some(Operation::Revert) => "Revert aborted",
                    Some(Operation::Rebase { .. }) => "Rebase aborted",
                    Some(Operation::Conflicts) | None => return,
                };
                self.clear_diff();
                self.path_op(Some(done.into()), git::merge::abort);
            }
            Command::ShowConflict(path) => {
                self.emit(Event::Navigate(View::Changes));
                self.state.selection = Selection::WorkingTree;
                self.state.set_details(None);
                self.load_diff(DiffRequest::Unstaged(path));
            }
            Command::ResolveBlock { path, n, pick } => {
                self.git_op(None, move |repo| git::merge::resolve_block(repo, &path, n, pick));
            }
            Command::ResolveFile { path, pick } => {
                let done = Some(format!("Resolved {path}"));
                self.git_op(done, move |repo| git::merge::resolve_file(repo, &path, pick));
            }
            Command::MarkResolved(path) => {
                let done = Some(format!("Marked {path} as resolved"));
                self.git_op(done, move |repo| git::merge::mark_resolved(repo, &path));
            }

            // --- remote transports ----------------------------------------
            // One transport at a time: the status line shows a single progress.
            Command::Fetch
            | Command::Pull
            | Command::Push
            | Command::ForcePush(_)
            | Command::PullBranch(_)
            | Command::PushBranch(_)
            | Command::Sync
            | Command::PushTag(_)
                if self.state.transfer.is_some() => {}
            Command::Fetch => {
                let Some(path) = self.open_path() else { return };
                self.start_transfer("Fetching");
                self.transport(transfer::fetch_op(path, None, self.state.settings.fetch.prune));
            }
            Command::Pull | Command::Sync => {
                let Some(path) = self.open_path() else { return };
                self.internal.syncing = matches!(command, Command::Sync);
                self.start_transfer(if self.internal.syncing { "Syncing" } else { "Pulling" });
                self.transport(transfer::pull_op(path, None, None, self.state.settings.fetch.prune));
            }
            Command::PullBranch(branch) => {
                let Some(path) = self.open_path() else { return };
                self.start_transfer("Pulling");
                self.transport(transfer::pull_op(path, None, Some(branch), self.state.settings.fetch.prune));
            }
            Command::Push => {
                let Some(path) = self.open_path() else { return };
                self.start_transfer("Pushing");
                self.transport(transfer::push_op(path, None, None, false));
            }
            Command::PushBranch(branch) => {
                let Some(path) = self.open_path() else { return };
                self.start_transfer("Pushing");
                self.transport(transfer::push_op(path, None, Some(branch), false));
            }
            Command::ForcePush(branch) => {
                let Some(path) = self.open_path() else { return };
                if !self.answers_open_repo() {
                    return;
                }
                self.start_transfer("Force pushing");
                self.transport(transfer::push_op(path, None, branch, true));
            }
            Command::PushTag(tag) => {
                let Some(path) = self.open_path() else { return };
                self.start_transfer("Pushing tag");
                self.transport(transfer::push_tag_op(path, None, tag));
            }
            Command::AnswerCredentials(answer) => {
                if let Some(ask) = self.internal.credential.take() {
                    let answered = answer.is_some();
                    ask.answer(answer);
                    if answered && let Some(t) = &mut self.state.transfer {
                        t.detail = "Authenticating…".into();
                    }
                }
            }
            Command::CloneRepo(url) => self.begin_clone(url),

            // --- working tree ---------------------------------------------
            Command::StageFile(path) => self.index_op(None, move |repo| git::status::stage(repo, &path)),
            Command::UnstageFile(path) => self.index_op(None, move |repo| git::status::unstage(repo, &path)),
            Command::DiscardFile(path) => {
                let done = Some(format!("Discarded changes to {path}"));
                self.index_op(done, move |repo| git::status::discard(repo, &path));
            }
            Command::StageAll => {
                // Conflicts are left to the resolver (staging would commit markers).
                let paths: Vec<String> = self
                    .state
                    .status
                    .unstaged
                    .iter()
                    .filter(|e| e.change != git::ChangeKind::Conflicted)
                    .map(|e| e.path.clone())
                    .collect();
                self.index_op(None, move |repo| {
                    for p in &paths {
                        git::status::stage(repo, p)?;
                    }
                    Ok(())
                });
            }
            Command::UnstageAll => {
                let paths: Vec<String> = self.state.status.staged.iter().map(|e| e.path.clone()).collect();
                self.index_op(None, move |repo| {
                    for p in &paths {
                        git::status::unstage(repo, p)?;
                    }
                    Ok(())
                });
            }
            Command::ApplyHunk { index, header, op } => {
                use git::diff::HunkOp;
                // Each op only makes sense on its side of the file.
                let path = match (&self.state.diff_request, op) {
                    (Some(DiffRequest::Unstaged(p)), HunkOp::Stage | HunkOp::Discard)
                    | (Some(DiffRequest::Staged(p)), HunkOp::Unstage) => p.clone(),
                    _ => return,
                };
                // The status read that follows re-reads this file's diff,
                // falling back to its other side once no hunk is left on this one.
                self.index_op(None, move |repo| git::diff::apply_hunk(repo, &path, index, &header, op));
            }

            // --- diff view & editor ---------------------------------------
            Command::ShowDiff(request) => {
                // Opening another file leaves the editor.
                if self.state.edit.as_ref().is_some_and(|e| e.file.path != request.path()) {
                    self.state.edit = None;
                }
                self.load_diff(request);
            }
            Command::CloseDiff => self.clear_diff(),
            Command::StartEdit => {
                let (Some(root), Some(DiffRequest::Unstaged(rel))) =
                    (self.open_path(), self.state.diff_request.clone())
                else {
                    return;
                };
                let generation = self.internal.edit_gen;
                self.blocking(move || Finished::EditLoaded(generation, git::workfile::read(&root, &rel)));
            }
            Command::EditDirty(dirty) => {
                if let Some(edit) = &mut self.state.edit {
                    edit.dirty = dirty;
                }
            }
            Command::SaveEdit(text) => {
                let Some(root) = self.open_path() else { return };
                let Some(edit) = self.state.edit.as_mut().filter(|e| e.dirty && !e.saving) else {
                    return;
                };
                edit.saving = true;
                let file = edit.file.clone();
                self.blocking(move || Finished::EditSaved(git::workfile::write(&root, &file, &text)));
            }
            Command::CancelEdit => {
                self.state.edit = None;
                // An edit still loading doesn't reopen.
                self.internal.edit_gen += 1;
            }

            // --- file browser ---------------------------------------------
            Command::BrowseFiles(None) => self.close_files(),
            Command::BrowseFiles(Some(source)) => {
                if self.state.repo_path.is_none() {
                    return;
                }
                // The open file stays open: it is re-read from the new source once listed.
                let (paths, open) = match self.state.files.take() {
                    Some(f) if f.source == source => (f.paths, f.open),
                    Some(f) => (Default::default(), f.open),
                    None => Default::default(),
                };
                self.state.files = Some(FileBrowser { source, paths, open });
                self.state.files_rev += 1;
                self.list_files();
                self.emit(Event::Navigate(View::Files));
            }
            Command::OpenFile(rel) => self.read_file(rel),

            // --- pull requests --------------------------------------------
            Command::RefreshPulls { .. }
            | Command::SelectPull(_)
            | Command::CreatePull { .. }
            | Command::MergePull { .. }
            | Command::ClosePull(_)
            | Command::ReviewPull { .. }
            | Command::CommentPull { .. }
            | Command::CheckoutPull(_)
            | Command::OpenPullPage(_)
            | Command::OpenLink(_) => self.pull_command(command),

            // --- actions --------------------------------------------------
            Command::RefreshActions { .. }
            | Command::SelectRun(_)
            | Command::DispatchWorkflow { .. }
            | Command::RerunRun { .. }
            | Command::CancelRun(_) => self.actions_command(command),

            // --- commit composer ------------------------------------------
            Command::Commit(message) => {
                let identity = self.state.identity.clone();
                let Some(path) = self.open_path() else { return };
                if message.trim().is_empty() {
                    self.notify_error("Write a commit message first.".into());
                    return;
                }
                let ongoing = self.state.ongoing.as_ref().map(|o| o.op.clone());
                // Our stopped rebase commits its step, then goes on (git's goes on with git).
                if let Some(Operation::Rebase { ours: true, picks, .. }) = ongoing {
                    if self.state.rebase_running {
                        return;
                    }
                    self.state.rebase_running = true;
                    let busy = if picks { "Continuing the cherry-pick…" } else { "Continuing the rebase…" };
                    self.state.busy = Some(busy.into());
                    let generation = self.internal.repo_gen;
                    self.blocking(move || {
                        Finished::RebaseResumed(generation, git::rebase::resume(&path, &message, &identity))
                    });
                    return;
                }
                let amend = self.state.amend;
                let concluding = matches!(ongoing, Some(Operation::Merge | Operation::CherryPick | Operation::Revert));
                self.state.busy = Some(if amend { "Amending…" } else { "Committing…" }.into());
                self.blocking(move || {
                    let result = (|| {
                        let repo = git::repo::open(&path)?;
                        if concluding {
                            return git::merge::conclude(&repo, &message, &identity);
                        }
                        let oid = if amend {
                            git::commit::amend(&repo, &message, &identity)?
                        } else {
                            git::commit::create(&repo, &message, &identity)?
                        };
                        Ok(oid.to_string())
                    })();
                    Finished::CommitDone(amend, result)
                });
            }
            Command::SetAmend(true) => {
                self.state.amend = true;
                self.load_amend_base();
            }
            Command::SetAmend(false) => self.untick_amend(),

            // --- settings & integrations ----------------------------------
            Command::SaveIdentity(identity) => {
                self.internal.git_identity = identity.clone();
                self.state.settings.author_name = identity.name.clone();
                self.state.settings.author_email = identity.email.clone();
                self.save_settings();
                self.refresh_identity();
                if self.state.repo_path.is_some() {
                    self.git_op(None, move |repo| git::repo::write_identity(repo, &identity));
                }
            }
            Command::SetFetchPrune(on) => {
                self.state.settings.fetch.prune = on;
                self.save_settings();
            }
            Command::ConnectForge { kind, url, token } => {
                let token = token.trim().to_string();
                let url = url.filter(|u| !u.trim().is_empty());
                let url = match kind {
                    ForgeKind::GitHub => None,
                    ForgeKind::Gitea => url.map(|u| crate::gitea::normalize_base(&u)),
                    ForgeKind::AzureDevOps => url.map(|u| crate::azure::normalize_org(&u)),
                };
                if kind == ForgeKind::Gitea && (url.is_none() || token.is_empty()) {
                    self.notify_error("Enter both a Gitea server URL and a token.".into());
                    return;
                }
                if kind == ForgeKind::AzureDevOps && (url.is_none() || token.is_empty()) {
                    self.notify_error("Enter both an Azure DevOps organization and a token.".into());
                    return;
                }
                if token.is_empty() {
                    return;
                }
                if let Some(refused) = url.as_deref().and_then(crate::forge::insecure_server) {
                    self.notify_error(refused);
                    return;
                }
                self.state.forge_connecting = true;
                self.spawn(Effect::future(async move {
                    let result = match (kind, url.clone()) {
                        (ForgeKind::Gitea, Some(base)) => crate::gitea::verify_token(base, token.clone()).await,
                        (ForgeKind::AzureDevOps, Some(org)) => crate::azure::verify_token(org, token.clone()).await,
                        _ => crate::github::verify_token(token.clone()).await,
                    };
                    Finished::ForgeTokenVerified { kind, url, token, result }.into()
                }));
            }
            Command::ForgeSearch { account, query } => {
                let Some(target) = self.state.forge(&account).map(|f| f.account.clone()) else {
                    self.notify_error("Connect an account in Settings first.".into());
                    return;
                };
                let Some(token) = self.forge_token(&target) else {
                    self.notify_error(format!("No token for {} — reconnect it in Settings.", target.label()));
                    return;
                };
                if let Some(conn) = self.state.forges.iter_mut().find(|f| f.account.id() == account) {
                    conn.busy = true;
                }
                self.spawn(Effect::future(async move {
                    let result = list_or_search(target, token, query.trim().to_string()).await;
                    Finished::ForgeReposLoaded { account, result }.into()
                }));
            }
            Command::DisconnectForge(id) => {
                let Some(pos) = self.state.forges.iter().position(|f| f.account.id() == id) else {
                    return;
                };
                let conn = self.state.forges.remove(pos);
                let _ = crate::auth::delete_forge_token(&conn.account);
                self.internal.forge_tokens.remove(&id);
                self.state.settings.forge_accounts.retain(|a| a.id() != id);
                self.save_settings();
                self.sync_forge_link();
            }
            Command::CheckForUpdates { interactive } => {
                if self.state.update.is_busy() {
                    return;
                }
                self.state.update = UpdateState::Checking;
                self.spawn(Effect::future(async move {
                    Finished::UpdateChecked { interactive, result: update::check().await }.into()
                }));
            }
            Command::InstallUpdate => {
                let release = self.state.update_release.as_ref();
                let (Some(asset), Some(app)) = (release.and_then(|r| r.archive.clone()), self.state.update_app.clone())
                else {
                    return;
                };
                if self.state.update.is_busy() {
                    return;
                }
                use futures::StreamExt;
                let version = release.map(|r| r.version.clone()).unwrap_or_default();
                self.state.update = UpdateState::Downloading(0.0);
                let events = update::install(asset, version, app);
                self.spawn(Effect::stream(events.map(|e| Finished::UpdateInstall(e).into())));
            }
            Command::OpenReleasePage => {
                if let Some(release) = &self.state.update_release {
                    update::open_page(&release.page_url);
                }
            }
        }
    }

    pub(super) fn done(&mut self, done: Finished) {
        match done {
            Finished::WorkerPanicked(e) => {
                self.internal.polling = false;
                self.state.busy = None;
                self.notify_error(e);
            }
            // Landed after the repo was closed (workspace switch / removal) or
            // another one was asked for: the last request wins.
            Finished::RepoLoaded(generation, _) if generation != self.internal.repo_gen => {}
            Finished::RepoLoaded(_, Ok(data)) => self.repo_loaded(*data),
            Finished::RepoLoaded(_, Err(e)) => {
                self.internal.opening = None;
                self.end_opening_busy();
                self.notify_error(format!("Couldn't open repository: {e}"));
            }
            // A page for another repo, or overtaken by a further "load more"
            // (or a reload that reset the limit): drop it.
            Finished::GraphPage(generation, limit, _)
                if generation != self.internal.repo_gen || limit != self.state.graph_limit => {}
            Finished::GraphPage(_, _, Ok(graph)) => {
                self.state.set_graph(graph);
            }
            // Couldn't build it alone: a full reload reports what's wrong.
            Finished::GraphPage(_, _, Err(_)) => self.reload(),
            Finished::WorkingTreePolled { generation, seq, poll, result } => {
                if poll {
                    self.internal.polling = false;
                }
                // Another repo's, or older than a status already applied.
                if generation != self.internal.repo_gen || seq < self.internal.status_applied {
                    return;
                }
                let status = match result {
                    Ok(status) => status,
                    // A poll failing (a repo mid-rewrite) stays quiet: the next one will tell.
                    Err(_) if poll => return,
                    Err(e) => return self.notify_error(format!("Couldn't read the working tree: {e}")),
                };
                self.internal.status_applied = seq;
                // The open repo's column of the side-by-side changes follows its edits.
                if let Some(path) = self.open_path().filter(|p| self.state.changes.contains_key(p)) {
                    self.read_changes(path);
                }
                // The open working-tree diff can change without the status
                // changing (a modified file modified again): always re-read it;
                // `DiffLoaded` drops it if identical.
                if let Some(r @ (DiffRequest::Unstaged(_) | DiffRequest::Staged(_))) = self.state.diff_request.clone()
                {
                    self.load_diff(r);
                }
                if status == self.state.status {
                    // Same files: only the open one may have changed.
                    self.refresh_working_files(false);
                } else {
                    // Clean ↔ dirty adds or removes the graph's WIP row.
                    let wip_moved = status.is_clean() != self.state.status.is_clean();
                    // The WIP row's file count rides on `status`, not the
                    // graph: front ends drawing it watch `status_rev`.
                    let count_moved = status.total_changes() != self.state.status.total_changes();
                    self.state.status = status;
                    self.state.touch_status();
                    // After the status: the graph page and the file list are built from it.
                    if wip_moved {
                        self.load_graph_page();
                    }
                    self.refresh_working_files(true);
                    // The overview row counts the changes.
                    if count_moved && let Some(path) = self.open_path() {
                        self.summarize(path);
                    }
                }
            }
            Finished::ScanDone(found) => {
                let mut added = Vec::new();
                for path in found {
                    added.extend(self.add_to_workspace(path));
                }
                self.state.busy = None;
                match added.len() {
                    0 => self.notify_info("No new repositories found".into()),
                    1 => self.notify_success("Added 1 repository".into()),
                    n => self.notify_success(format!("Added {n} repositories")),
                }
                self.emit(Event::Navigate(View::Overview));
                for path in added {
                    self.summarize(path);
                }
            }
            Finished::ChangesLoaded(path, result) => {
                // Dropped if the view closed or the repo left the workspace meanwhile.
                if self.state.changes_shown && self.state.workspace().is_some_and(|ws| ws.contains(&path)) {
                    self.state.set_changes(path, result.map_err(|e| e.to_string()));
                }
            }
            Finished::SummaryLoaded(path, result) => {
                // Ignore rows for repos that left the workspace meanwhile.
                if self.state.workspace().is_some_and(|ws| ws.contains(&path)) {
                    let branch = |s: Option<&Result<git::summary::RepoSummary, String>>| {
                        s.and_then(|s| s.as_ref().ok()).map(|s| s.head_branch.clone())
                    };
                    let result = result.map_err(|e| e.to_string());
                    if branch(self.state.summaries.get(&path)) != branch(Some(&result)) {
                        self.state.touch_changes(&path);
                    }
                    self.state.summaries.insert(path, result);
                }
            }
            Finished::BulkDone(path, result) => {
                if let Some(bulk) = &mut self.state.bulk {
                    bulk.pending = bulk.pending.saturating_sub(1);
                    bulk.done += 1;
                    if let Err(e) = result {
                        bulk.failures.push(format!("{}: {e}", repo_display_name(&path)));
                    }
                }
                self.summarize(path.clone());
                if self.state.repo_path.as_deref() == Some(path.as_path()) {
                    self.reload();
                }
                if let Some(bulk) = self.state.bulk.take_if(|b| b.pending == 0) {
                    let verb = match bulk.kind {
                        BulkKind::Fetch => "Fetched",
                        BulkKind::Pull => "Pulled",
                    };
                    let ok = bulk.done - bulk.failures.len();
                    // One form per count (translations need them whole).
                    let tally = if bulk.done == 1 {
                        format!("{verb} {ok} of 1 repository")
                    } else {
                        format!("{verb} {ok} of {} repositories", bulk.done)
                    };
                    if bulk.failures.is_empty() {
                        self.notify_success(tally);
                    } else {
                        self.notify_error(format!("{tally} — {}", bulk.failures.join(" · ")));
                    }
                }
            }
            // Drop details (or their error) for a commit the user has already moved past.
            Finished::CommitDetailsLoaded(oid, _) if self.state.selection != Selection::Commit(oid.clone()) => {}
            Finished::CommitDetailsLoaded(_, Ok(details)) => {
                let first = details.files.first().map(|f| DiffRequest::Commit {
                    oid: details.oid.clone(),
                    path: f.path.clone(),
                });
                self.state.set_details(Some(details));
                if self.state.diff_request.is_none()
                    && let Some(request) = first
                {
                    self.load_diff(request);
                }
            }
            Finished::CommitDetailsLoaded(_, Err(e)) => self.notify_error(e.to_string()),
            Finished::CheckoutCommitAttempted(_, Ok(SwitchOutcome::Switched), oid) => {
                self.state.busy = None;
                self.notify_success(format!("Checked out {}", git::short_hex(&oid)));
                self.reload();
            }
            Finished::CheckoutCommitAttempted(generation, Ok(SwitchOutcome::WouldConflict), oid) => {
                self.state.busy = None;
                self.prompt(generation, Prompt::AutoStash(AutoStashTarget::Commit(oid)));
            }
            Finished::CheckoutCommitAttempted(_, Err(e), _) => {
                self.state.busy = None;
                self.notify_error(e.to_string());
            }
            Finished::SwitchAttempted(_, branch, Ok(SwitchOutcome::Switched)) => {
                self.state.busy = None;
                self.notify_success(format!("Switched to {branch}"));
                self.reload();
            }
            Finished::BranchCreated(_, branch, Ok(SwitchOutcome::Switched)) => {
                self.state.busy = None;
                self.notify_success(format!("Created and switched to {branch}"));
                self.reload();
            }
            // Created but blocked by local changes: show it, then offer to auto-stash.
            Finished::BranchCreated(generation, branch, Ok(SwitchOutcome::WouldConflict)) => {
                self.reload();
                self.done(Finished::SwitchAttempted(generation, branch, Ok(SwitchOutcome::WouldConflict)));
            }
            Finished::BranchCreated(generation, branch, Err(e)) => {
                self.done(Finished::SwitchAttempted(generation, branch, Err(e)))
            }
            Finished::SwitchAttempted(generation, branch, Ok(SwitchOutcome::WouldConflict)) => {
                // Local changes block the checkout — offer to auto-stash them.
                self.state.busy = None;
                self.prompt(generation, Prompt::AutoStash(AutoStashTarget::Branch(branch)));
            }
            Finished::SwitchAttempted(_, _, Err(e)) => {
                self.state.busy = None;
                self.notify_error(e.to_string());
            }
            Finished::AutoStashDone(Ok(outcome)) => {
                self.state.busy = None;
                match outcome {
                    AutoStashOutcome::SwitchedStashKept => self.notify_error(
                        "Switched, but restoring your changes hit a conflict — \
                         they're saved in a stash."
                            .into(),
                    ),
                    AutoStashOutcome::Restored => {
                        self.notify_success("Switched — your local changes were restored".into())
                    }
                    _ => self.notify_success("Switched".into()),
                }
                self.reload();
            }
            Finished::AutoStashDone(Err(e)) => {
                self.state.busy = None;
                self.notify_error(e.to_string());
            }
            Finished::WorktreeCreated { generation, path, open, result } => {
                self.state.busy = None;
                match result {
                    Ok(()) => {
                        let folder = path.file_name().unwrap_or(path.as_os_str()).to_string_lossy();
                        self.notify_success(format!("Created worktree {folder}"));
                        if open {
                            self.command(Command::OpenRepo(path));
                        } else if self.is_open_gen(generation) {
                            self.reload();
                        }
                    }
                    Err(e) => self.notify_error(e.to_string()),
                }
            }
            Finished::GitOpDone(done, AfterOp::Reload, Ok(())) => {
                self.state.busy = None;
                if let Some(done) = done {
                    self.notify_success(done);
                }
                self.reload();
            }
            // Index / working-file ops never set `busy`: leave another op's line.
            Finished::GitOpDone(done, AfterOp::Status, Ok(())) => {
                if let Some(done) = done {
                    self.notify_success(done);
                }
                if let Some(path) = self.open_path() {
                    self.read_status(path, false);
                }
            }
            Finished::GitOpDone(_, after, Err(e)) => {
                if after == AfterOp::Reload {
                    self.state.busy = None;
                }
                self.notify_error(e.to_string());
            }
            Finished::RebasePlanned(generation, Ok(plan)) => {
                if self.is_open_gen(generation) {
                    self.state.rebase = Some(plan);
                    self.state.rebase_running = false;
                }
                self.prompt(generation, Prompt::RebaseEditor);
            }
            Finished::RebasePlanned(_, Err(e)) => self.notify_error(e.to_string()),
            Finished::RebaseDone(generation, op, result) => self.rebase_done(generation, Some(op), result),
            Finished::RebaseResumed(generation, result) => {
                // Going on committed the composer's message.
                if self.is_open_gen(generation) && matches!(result, Ok(RebaseRun::Finished(_) | RebaseRun::Stopped(_))) {
                    self.emit(Event::Composer(ComposerEdit::Clear));
                }
                self.rebase_done(generation, None, result);
            }
            Finished::Applied(generation, op, done, result) => {
                self.state.busy = None;
                match result {
                    Ok(Applied::Done) => self.notify_success(done),
                    Ok(Applied::WouldConflict(files)) => self.prompt(generation, Prompt::Conflicts { op, files }),
                    Ok(Applied::Stopped(files)) => self.stopped_on_conflicts(generation, files),
                    Err(e) => self.notify_error(e.to_string()),
                }
                self.reload();
            }
            Finished::MergeDone(generation, rev, result) => {
                self.state.busy = None;
                // A Sync's push follows only a merge of the repository still open.
                let push = std::mem::take(&mut self.internal.push_after_merge) && self.is_open_gen(generation);
                match result {
                    Ok(MergeOutcome::UpToDate) => self.notify_info("Already up to date".into()),
                    Ok(MergeOutcome::FastForwarded { to }) => {
                        self.notify_success(format!("Fast-forwarded to {to}"));
                    }
                    Ok(MergeOutcome::Merged { commit }) => {
                        self.notify_success(format!("Merged — created {commit}"));
                        if push {
                            self.reload();
                            self.command(Command::Push);
                            return;
                        }
                    }
                    Ok(MergeOutcome::WouldConflict(files)) => {
                        self.prompt(generation, Prompt::Conflicts { op: ConflictOp::Merge(rev), files });
                    }
                    Ok(MergeOutcome::Stopped(files)) => self.stopped_on_conflicts(generation, files),
                    Err(e) => self.notify_error(e.to_string()),
                }
                self.reload();
            }
            // Answers an older request (another file was opened, or the diff closed).
            Finished::ConflictLoaded(generation, _) | Finished::DiffLoaded(generation, _)
                if generation != self.internal.diff_gen => {}
            Finished::ConflictLoaded(_, Ok(file)) => {
                // Only if that file is still the one on screen.
                if self.state.diff_request.as_ref().map(DiffRequest::path) == Some(file.path.as_str()) {
                    self.state.conflict = Some(file);
                    self.state.diff_rev += 1;
                }
            }
            Finished::ConflictLoaded(_, Err(e)) => self.notify_error(e.to_string()),
            Finished::Transfer(generation, event) => self.handle_transfer(generation, event),
            Finished::DiffLoaded(_, Ok(Some(loaded))) => {
                let load::LoadedDiff { request, file, rows, image, highlight } = *loaded;
                // A refresh that found nothing new (same text, same image bytes): keep what is on screen.
                if self.state.diff_image == image
                    && self.state.diff_file.as_deref() == Some(&file)
                    && self.state.diff_request.as_ref().map(DiffRequest::path) == Some(request.path())
                {
                    self.state.diff_request = Some(request);
                    return;
                }
                self.state.diff_rows = Arc::new(rows);
                self.state.diff_highlight = highlight.map(Arc::new);
                self.state.diff_file = Some(Arc::new(file));
                self.state.diff_image = image;
                self.state.diff_request = Some(request);
                self.state.diff_rev += 1;
            }
            // The file no longer has changes (committed, discarded…). Unsaved
            // edits keep the editor open: saving them makes it a change again.
            Finished::DiffLoaded(_, Ok(None)) => {
                if !self.state.edit.as_ref().is_some_and(|e| e.dirty) {
                    self.clear_diff();
                }
            }
            Finished::DiffLoaded(_, Err(e)) => {
                self.notify_error(e.to_string());
                self.clear_diff();
            }
            Finished::FilesListed(generation, ..) if generation != self.internal.files_gen => {}
            Finished::FilesListed(_, Ok(paths)) => self.files_listed(paths),
            Finished::FilesListed(_, Err(e)) => {
                // The open file was read from the previous source: don't leave it under this one.
                self.drop_open_file();
                self.notify_error(format!("Couldn't list the files: {e}"));
            }
            Finished::FileRead(generation, _) if generation != self.internal.file_gen => {}
            Finished::FileRead(_, Ok(file)) => {
                let Some(files) = self.state.files.as_mut() else { return };
                if files.open.as_deref() != Some(&file) {
                    files.open = Some(Arc::new(file));
                    self.state.file_rev += 1;
                }
            }
            Finished::FileRead(_, Err(e)) => self.notify_error(format!("Couldn't open the file: {e}")),
            Finished::EditLoaded(generation, _) if generation != self.internal.edit_gen => {}
            Finished::EditLoaded(_, Ok(file)) => {
                // Only if that file's diff is still the one on screen.
                if matches!(&self.state.diff_request, Some(DiffRequest::Unstaged(p)) if *p == file.path) {
                    self.state.edit = Some(EditSession { file, dirty: false, saving: false });
                }
            }
            Finished::EditLoaded(_, Err(e)) => self.notify_error(e.to_string()),
            Finished::EditSaved(Ok(())) => {
                if let Some(edit) = self.state.edit.take() {
                    self.notify_success(format!("Saved {}", edit.file.path));
                }
                // The reload refreshes status and re-reads this file's diff.
                self.reload();
            }
            Finished::EditSaved(Err(e)) => {
                if let Some(edit) = &mut self.state.edit {
                    edit.saving = false;
                }
                self.notify_error(e.to_string());
            }
            Finished::CommitDone(amended, Ok(oid)) => {
                self.emit(Event::Composer(ComposerEdit::Clear));
                self.state.busy = None;
                // What the commit did when it started, not the checkbox now.
                let verb = if amended { "Amended" } else { "Committed" };
                self.state.amend = false;
                self.state.amend_base = None;
                self.notify_success(format!("{verb} {}", git::short_hex(&oid)));
                self.reload();
            }
            Finished::CommitDone(_, Err(e)) => {
                self.state.busy = None;
                self.notify_error(e.to_string());
            }
            Finished::AmendBaseLoaded(Ok(base)) => {
                if !self.state.amend {
                    return;
                }
                // Prefill once, when the box is ticked — not on every reload.
                if self.state.amend_base.is_none() {
                    self.emit(Event::Composer(ComposerEdit::Prefill(base.message.clone())));
                }
                self.state.amend_base = Some(base);
            }
            Finished::AmendBaseLoaded(Err(e)) => {
                self.state.amend = false;
                self.state.amend_base = None;
                self.notify_error(e.to_string());
            }
            Finished::ForgeTokenVerified { kind, url, token, result: Ok(login) } => {
                self.state.forge_connecting = false;
                let account = ForgeAccount { kind, url, login };
                // Persist the token under the verified account.
                if let Err(e) = crate::auth::store_forge_token(&account, &token) {
                    self.notify_error(format!("Keychain error: {e}"));
                }
                self.internal.forge_tokens.insert(account.id(), token.clone());
                self.state.settings.add_forge(account.clone());
                self.save_settings();
                let id = account.id();
                match self.state.forges.iter_mut().find(|f| f.account.id() == id) {
                    Some(conn) => conn.busy = true,
                    None => self.state.forges.push(ForgeConn { busy: true, ..ForgeConn::new(account.clone()) }),
                }
                self.notify_success(format!("Connected to {} as {}", kind.label(), account.login));
                self.sync_forge_link();
                self.emit(Event::ForgeConnected(id.clone()));
                // Immediately load the account's repos.
                self.spawn(Effect::future(async move {
                    let result = list_or_search(account, token, String::new()).await;
                    Finished::ForgeReposLoaded { account: id, result }.into()
                }));
            }
            Finished::ForgeTokenVerified { kind, result: Err(e), .. } => {
                self.state.forge_connecting = false;
                self.notify_error(match kind {
                    ForgeKind::GitHub => format!("Token rejected: {e}"),
                    ForgeKind::Gitea => format!("Gitea token rejected: {e}"),
                    ForgeKind::AzureDevOps => format!("Azure DevOps token rejected: {e}"),
                });
            }
            done @ (Finished::PullsListed { .. }
            | Finished::PullLoaded { .. }
            | Finished::PullUpstream { .. }
            | Finished::PullActed { .. }) => self.pull_done(done),
            done @ (Finished::WorkflowsListed { .. }
            | Finished::RunsListed { .. }
            | Finished::RunLoaded { .. }
            | Finished::ActionsActed { .. }) => self.actions_done(done),
            Finished::ForgeReposLoaded { account, result } => {
                // Dropped if the account was disconnected meanwhile.
                let Some(conn) = self.state.forges.iter_mut().find(|f| f.account.id() == account) else {
                    return;
                };
                conn.busy = false;
                match result {
                    Ok(repos) => conn.repos = repos,
                    Err(e) => {
                        if e == crate::forge::TOKEN_REJECTED {
                            self.internal.forge_tokens.remove(&account);
                        }
                        self.notify_error(e);
                    }
                }
            }
            Finished::ForgeTokenLoaded { account, token } => {
                // A token stored since (a reconnect) is newer; a disconnected account needs none.
                if let Some(token) = token.filter(|_| self.state.forge(&account).is_some()) {
                    self.internal.forge_tokens.entry(account).or_insert(token);
                }
            }
            // An install started meanwhile owns the state.
            Finished::UpdateChecked { .. } if self.state.update.is_busy() && self.state.update != UpdateState::Checking => {}
            Finished::UpdateChecked { interactive, result } => match result {
                Ok(release) if update::is_newer(&release.version, update::app_version()) => {
                    self.state.update_release = Some(release);
                    self.state.update = UpdateState::Available;
                    self.emit(Event::UpdateAvailable);
                }
                Ok(_) => self.state.update = if interactive { UpdateState::UpToDate } else { UpdateState::Idle },
                Err(e) => self.state.update = if interactive { UpdateState::Failed(e) } else { UpdateState::Idle },
            },
            Finished::UpdateInstall(event) => match event {
                InstallEvent::Progress(p) => self.state.update = UpdateState::Downloading(p),
                InstallEvent::Installing => self.state.update = UpdateState::Installing,
                InstallEvent::Done(Ok(())) => self.emit(Event::Relaunch),
                InstallEvent::Done(Err(e)) => self.state.update = UpdateState::Failed(e),
            },
        }
    }
}

/// List an account's own repositories (empty query) or search its server.
async fn list_or_search(account: ForgeAccount, token: String, query: String) -> Result<Vec<RepoEntry>, String> {
    match (account.kind, account.url) {
        (ForgeKind::Gitea, Some(base)) if query.is_empty() => crate::gitea::list_repos(base, token).await,
        (ForgeKind::Gitea, Some(base)) => crate::gitea::search_repos(base, token, query).await,
        (ForgeKind::Gitea, None) => Err("This Gitea account has no server URL.".into()),
        (ForgeKind::AzureDevOps, Some(org)) if query.is_empty() => crate::azure::list_repos(org, token).await,
        (ForgeKind::AzureDevOps, Some(org)) => crate::azure::search_repos(org, token, query).await,
        (ForgeKind::AzureDevOps, None) => Err("This Azure DevOps account has no organization URL.".into()),
        (ForgeKind::GitHub, _) if query.is_empty() => crate::github::list_repos(token).await,
        (ForgeKind::GitHub, _) => crate::github::search_repos(token, query).await,
    }
}
