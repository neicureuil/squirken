//! `Core::update`'s handlers: commands from the front end, then completions of
//! background work, then the helpers both share.

use std::path::{Path, PathBuf};
use std::sync::Arc;

use crate::forge::{ForgeAccount, ForgeKind, RepoEntry};
use crate::git::branch::SwitchOutcome;
use crate::git::merge::{Applied, MergeOutcome, Operation};
use crate::git::rebase::RebaseRun;
use crate::git::remote::{PullOutcome, PushOutcome, RemoteProgress};
use crate::git::repo::Identity;
use crate::git::stash::AutoStashOutcome;
use crate::git::tree::TreeSource;
use crate::git::{self, GitError};
use crate::settings::{Workspace, WorkspaceIcon};
use crate::transfer::{self, TransferDone, TransferEvent};
use crate::update::{self, InstallEvent};
use crate::watcher::{RepoChange, WatchEvent};

use super::command::{
    AfterOp, AutoStashTarget, Command, ComposerEdit, ConflictOp, Finished, Event, IconChoice, Prompt, PromptKind,
};
use super::state::{
    BulkKind, BulkOp, DiffRequest, EditSession, FileBrowser, ForgeConn, Selection, Transfer, UpdateState, View,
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
                    self.state.settings.save();
                    self.state.summaries.clear();
                    self.state.changes.clear();
                    self.state.touch_changes();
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
                self.state.settings.save();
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
                self.state.settings.save();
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
                    settings.save();
                }
                self.state.settings.prune_icons();
            }
            Command::RemoveRepoFromWorkspace(path) => {
                if let Some(ws) = self.state.settings.active_mut() {
                    ws.repos.retain(|p| p != &path);
                }
                self.state.settings.save();
                self.state.summaries.remove(&path);
                if self.state.changes.remove(&path).is_some() {
                    self.state.touch_changes();
                }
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
                    self.state.changes.clear();
                    self.state.touch_changes();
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
                self.blocking(move || {
                    let result =
                        git::repo::open(&path).and_then(|repo| git::branch::checkout_commit(&repo, &oid));
                    Finished::CheckoutCommitAttempted(result, oid)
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
                self.blocking(move || {
                    let result = git::repo::open(&path).and_then(|repo| git::branch::switch(&repo, &name));
                    Finished::SwitchAttempted(name, result)
                });
            }
            Command::CheckoutRemote(name) => {
                let Some(path) = self.open_path() else { return };
                self.state.busy = Some(format!("Checking out {name}…"));
                self.blocking(move || {
                    let result = git::repo::open(&path).and_then(|repo| git::branch::checkout_remote(&repo, &name));
                    // Thread the *local* branch name through SwitchAttempted so
                    // the auto-stash flow targets the branch we actually created.
                    match result {
                        Ok((local, outcome)) => Finished::SwitchAttempted(local, Ok(outcome)),
                        Err(e) => Finished::SwitchAttempted(name, Err(e)),
                    }
                });
            }
            Command::AutoStash(target) => {
                let Some(path) = self.open_path() else { return };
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
                self.blocking(move || {
                    let result = git::repo::open(&path).and_then(|repo| {
                        create_branch(&repo, &name, target.as_deref())?;
                        git::branch::switch(&repo, &name)
                    });
                    Finished::BranchCreated(name, result)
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
            Command::RevertCommit(oid) => self.conflict_op(ConflictOp::Revert(oid), false),
            Command::ResetTo { oid, mode } => {
                let done = Some(format!("Reset ({}) to {}", mode.label(), git::short_hex(&oid)));
                self.git_op(done, move |repo| git::pick::reset(repo, &oid, mode));
            }
            Command::PlanRebase(oid) => {
                let Some(path) = self.open_path() else { return };
                self.blocking(move || {
                    let result = git::repo::open(&path).and_then(|repo| git::rebase::plan(&repo, &oid));
                    Finished::RebasePlanned(result)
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
            Command::RunRebase { autostash } => self.conflict_op(ConflictOp::Rebase { autostash }, false),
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

            // --- merging & conflicts --------------------------------------
            Command::MergeInto(rev) => self.conflict_op(ConflictOp::Merge(rev), false),
            Command::ResolveConflicts(op) => self.conflict_op(op, true),
            Command::Abort => {
                let done = match self.state.ongoing.as_ref().map(|o| &o.op) {
                    Some(Operation::Merge) => "Merge aborted",
                    Some(Operation::CherryPick) => "Cherry-pick aborted",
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
                self.blocking(move || Finished::EditLoaded(generation, git::worktree::read(&root, &rel)));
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
                self.blocking(move || Finished::EditSaved(git::worktree::write(&root, &file, &text)));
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
                if let Some(Operation::Rebase { ours: true, .. }) = ongoing {
                    if self.state.rebase_running {
                        return;
                    }
                    self.state.rebase_running = true;
                    self.state.busy = Some("Continuing the rebase…".into());
                    self.blocking(move || Finished::RebaseResumed(git::rebase::resume(&path, &message, &identity)));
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
                self.state.settings.save();
                self.refresh_identity();
                if self.state.repo_path.is_some() {
                    self.git_op(None, move |repo| git::repo::write_identity(repo, &identity));
                }
            }
            Command::SetFetchPrune(on) => {
                self.state.settings.fetch.prune = on;
                self.state.settings.save();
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
                let Some(conn) = self.state.forges.iter_mut().find(|f| f.account.id() == account) else {
                    self.notify_error("Connect an account in Settings first.".into());
                    return;
                };
                let Some(token) = crate::auth::load_forge_token(&conn.account) else {
                    let label = conn.account.label();
                    self.notify_error(format!("No token for {label} — reconnect it in Settings."));
                    return;
                };
                conn.busy = true;
                let target = conn.account.clone();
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
                self.state.settings.forge_accounts.retain(|a| a.id() != id);
                self.state.settings.save();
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
                let Ok(status) = result else { return };
                // Another repo's, or older than a status already applied.
                if generation != self.internal.repo_gen || seq < self.internal.status_applied {
                    return;
                }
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
                    // Clean ↔ dirty adds or removes the graph's WIP row: rebuild.
                    if status.is_clean() != self.state.status.is_clean() {
                        self.reload();
                        return;
                    }
                    // The WIP row's file count rides on `status`, not the
                    // graph: front ends drawing it watch `status_rev`.
                    let count_moved = status.total_changes() != self.state.status.total_changes();
                    self.state.status = status;
                    self.state.touch_status();
                    // After the status: the file list is built from it.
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
                    let result = result.map_err(|e| e.to_string());
                    if self.state.changes.get(&path).map(|r| &**r) != Some(&result) {
                        self.state.changes.insert(path, std::sync::Arc::new(result));
                        self.state.touch_changes();
                    }
                }
            }
            Finished::SummaryLoaded(path, result) => {
                // Ignore rows for repos that left the workspace meanwhile.
                if self.state.workspace().is_some_and(|ws| ws.contains(&path)) {
                    self.state.summaries.insert(path, result.map_err(|e| e.to_string()));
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
            Finished::CheckoutCommitAttempted(Ok(SwitchOutcome::Switched), oid) => {
                self.state.busy = None;
                self.notify_success(format!("Checked out {}", git::short_hex(&oid)));
                self.reload();
            }
            Finished::CheckoutCommitAttempted(Ok(SwitchOutcome::WouldConflict), oid) => {
                self.state.busy = None;
                self.emit(Event::Prompt(Prompt::AutoStash(AutoStashTarget::Commit(oid))));
            }
            Finished::CheckoutCommitAttempted(Err(e), _) => {
                self.state.busy = None;
                self.notify_error(e.to_string());
            }
            Finished::SwitchAttempted(branch, Ok(SwitchOutcome::Switched)) => {
                self.state.busy = None;
                self.notify_success(format!("Switched to {branch}"));
                self.reload();
            }
            Finished::BranchCreated(branch, Ok(SwitchOutcome::Switched)) => {
                self.state.busy = None;
                self.notify_success(format!("Created and switched to {branch}"));
                self.reload();
            }
            // Created but blocked by local changes: show it, then offer to auto-stash.
            Finished::BranchCreated(branch, Ok(SwitchOutcome::WouldConflict)) => {
                self.reload();
                self.done(Finished::SwitchAttempted(branch, Ok(SwitchOutcome::WouldConflict)));
            }
            Finished::BranchCreated(branch, Err(e)) => self.done(Finished::SwitchAttempted(branch, Err(e))),
            Finished::SwitchAttempted(branch, Ok(SwitchOutcome::WouldConflict)) => {
                // Local changes block the checkout — offer to auto-stash them.
                self.state.busy = None;
                self.emit(Event::Prompt(Prompt::AutoStash(AutoStashTarget::Branch(branch))));
            }
            Finished::SwitchAttempted(_, Err(e)) => {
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
            Finished::RebasePlanned(Ok(plan)) => {
                self.state.rebase = Some(plan);
                self.state.rebase_running = false;
                self.emit(Event::Prompt(Prompt::RebaseEditor));
            }
            Finished::RebasePlanned(Err(e)) => self.notify_error(e.to_string()),
            Finished::RebaseDone(autostash, result) => self.rebase_done(Some(ConflictOp::Rebase { autostash }), result),
            Finished::RebaseResumed(result) => {
                // Going on committed the composer's message.
                if matches!(result, Ok(RebaseRun::Finished(_) | RebaseRun::Stopped(_))) {
                    self.emit(Event::Composer(ComposerEdit::Clear));
                }
                self.rebase_done(None, result);
            }
            Finished::Applied(op, done, result) => {
                self.state.busy = None;
                match result {
                    Ok(Applied::Done) => self.notify_success(done),
                    Ok(Applied::WouldConflict(files)) => self.emit(Event::Prompt(Prompt::Conflicts { op, files })),
                    Ok(Applied::Stopped(files)) => self.stopped_on_conflicts(files),
                    Err(e) => self.notify_error(e.to_string()),
                }
                self.reload();
            }
            Finished::MergeDone(rev, result) => {
                self.state.busy = None;
                let push = std::mem::take(&mut self.internal.push_after_merge);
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
                        self.emit(Event::Prompt(Prompt::Conflicts { op: ConflictOp::Merge(rev), files }));
                    }
                    Ok(MergeOutcome::Stopped(files)) => self.stopped_on_conflicts(files),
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
            Finished::Transfer(event) => self.handle_transfer(event),
            Finished::DiffLoaded(_, Ok(Some(loaded))) => {
                let (request, file, image, highlight) = *loaded;
                // A refresh that found nothing new: keep the current rows.
                if image.is_none()
                    && self.state.diff_image.is_none()
                    && self.state.diff_file.as_ref() == Some(&file)
                    && self.state.diff_request.as_ref().map(DiffRequest::path) == Some(request.path())
                {
                    self.state.diff_request = Some(request);
                    return;
                }
                self.state.diff_rows = git::diff::to_side_by_side(&file);
                self.state.diff_highlight = highlight;
                self.state.diff_file = Some(file);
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
                self.state.settings.add_forge(account.clone());
                self.state.settings.save();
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
                    Err(e) => self.notify_error(e),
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

    fn repo_loaded(&mut self, data: load::RepoData) {
        let switching = self.state.repo_path.as_deref() != Some(data.info.path.as_path());
        let path = data.info.path.clone();
        self.internal.opening = None;
        self.end_opening_busy();
        self.state.repo_path = Some(path.clone());
        if switching || self.state.repo_key.is_none() {
            self.state.repo_key = Some(git::canonical(&path));
            // A new repository gets a new watcher (the last one may have failed).
            self.state.watcher_ok = true;
        }
        self.internal.decorations = Some(data.decorations.clone());
        // Anything opened becomes part of the active workspace. Skipped on
        // reloads of the same repo: it would only rewrite settings on disk.
        if switching {
            self.add_to_workspace(path.clone());
            self.state.settings.push_recent(path.clone());
            self.state.settings.save();
        }
        self.state.repo_info = Some(data.info);
        self.sync_forge_link();
        // Prefer git config identity over the saved default; a workspace
        // override beats both (see `refresh_identity`).
        if data.identity.is_complete() {
            self.emit(Event::IdentityDetected(data.identity.clone()));
        }
        self.internal.git_identity = data.identity;
        self.refresh_identity();
        // Each list's revision moves only if it changed: a reload where
        // nothing moved (a watcher event, a focus regained) resends nothing.
        let mut refs_moved = false;
        if !same_branches(&self.state.branches, &data.branches) {
            self.state.branches = data.branches;
            refs_moved = true;
        }
        if self.state.tags != data.tags {
            self.state.tags = data.tags;
            refs_moved = true;
        }
        if self.state.stashes != data.stashes {
            self.state.stashes = data.stashes;
            refs_moved = true;
        }
        if refs_moved {
            self.state.touch_refs();
        }
        if self.state.status != data.status {
            self.state.status = data.status;
            self.state.touch_status();
        }
        self.state.set_graph(data.graph);
        // The composer's commit now concludes the operation: an amend would be ignored.
        if self.state.amend && data.ongoing.as_ref().is_some_and(|o| o.op.concludes()) {
            self.untick_amend();
        }
        // An operation's prepared message came, moved on (a rebase step) or went: swap it in an unedited composer.
        let message = |o: &Option<git::merge::Ongoing>| o.as_ref().map(|o| o.message.clone()).unwrap_or_default();
        let (old, new) = (message(&self.state.ongoing), message(&data.ongoing));
        if old != new {
            if !old.is_empty() {
                self.emit(Event::Composer(ComposerEdit::ClearIf(old)));
            }
            if !new.is_empty() {
                self.emit(Event::Composer(ComposerEdit::Prefill(new)));
            }
        }
        self.state.ongoing = data.ongoing;
        // Opening a *different* repo: drop state tied to the old one (a stale
        // diff, a commit selection whose oid won't exist here).
        if switching {
            self.emit(Event::RepoSwitched);
            self.clear_diff();
            self.close_files();
            self.state.set_details(None);
            self.state.selection = Selection::None;
            self.state.amend = false;
            self.state.amend_base = None;
        } else if let Selection::Commit(oid) = &self.state.selection
            && !self.state.graph.nodes.iter().any(|n| n.oid == *oid)
        {
            // The selected commit left the graph (amended, reset away, hidden
            // by a filter): its details and diff are stale.
            self.state.selection = Selection::None;
            self.state.set_details(None);
            self.clear_diff();
        }
        // A checkout or a commit may have changed the working tree.
        self.refresh_working_files(true);
        // A working-tree diff may have changed under a stage/unstage.
        let first_conflict = std::mem::take(&mut self.internal.open_first_conflict)
            .then(|| self.state.ongoing.as_ref().and_then(|o| o.conflicts.first().cloned()))
            .flatten();
        match (first_conflict, self.state.diff_request.clone()) {
            (Some(path), _) => self.load_diff(DiffRequest::Unstaged(path)),
            (None, Some(r @ (DiffRequest::Unstaged(_) | DiffRequest::Staged(_)))) => self.load_diff(r),
            _ => {}
        }
        // HEAD may have moved (or been pushed) while amending.
        if self.state.amend {
            self.load_amend_base();
        }
        // The overview row for this repo is now known to be stale.
        self.summarize(path);
    }

    fn handle_transfer(&mut self, event: TransferEvent) {
        match event {
            TransferEvent::Progress(progress) => {
                let Some(t) = &mut self.state.transfer else { return };
                match progress {
                    RemoteProgress::Sideband(text) => t.detail = text,
                    RemoteProgress::Transfer { received_objects, total_objects, indexed_objects, received_bytes } => {
                        t.indeterminate = total_objects == 0;
                        t.fraction = if total_objects > 0 {
                            received_objects as f32 / total_objects as f32
                        } else {
                            0.0
                        };
                        t.detail = format!(
                            "{received_objects}/{total_objects} objects · {indexed_objects} indexed · {} KiB",
                            received_bytes / 1024
                        );
                    }
                    RemoteProgress::Push { current, total, bytes } => {
                        t.indeterminate = total == 0;
                        t.fraction = if total > 0 { current as f32 / total as f32 } else { 0.0 };
                        t.detail = format!("{current}/{total} objects · {} KiB", bytes / 1024);
                    }
                }
            }
            TransferEvent::Credentials(ask) => {
                if let Some(t) = &mut self.state.transfer {
                    t.detail = "Waiting for credentials…".into();
                }
                let request = ask.request.clone();
                // A question left unanswered would block its transport forever.
                if let Some(stale) = self.internal.credential.replace(ask) {
                    stale.answer(None);
                    self.emit(Event::PromptClosed(PromptKind::Credentials));
                }
                self.emit(Event::Prompt(Prompt::Credentials(request)));
            }
            TransferEvent::Done(Ok(done)) => {
                self.state.transfer = None;
                self.close_credentials();
                let syncing = std::mem::take(&mut self.internal.syncing);
                match done {
                    TransferDone::Cloned(path) => {
                        self.notify_success("Repository cloned".into());
                        self.emit(Event::Navigate(View::History));
                        self.open_repo(path);
                        self.state.busy = Some("Opening cloned repository…".into());
                        self.internal.busy_opening = true;
                    }
                    TransferDone::Pulled(outcome) => {
                        // Sync = pull, then push local commits. A fast-forward
                        // implies nothing was ahead; a merge pushes once it's clean.
                        let ahead = self.state.head_branch().is_some_and(|b| b.ahead > 0);
                        if syncing && outcome == PullOutcome::UpToDate && ahead {
                            self.command(Command::Push);
                            return;
                        }
                        match outcome {
                            PullOutcome::MergeRequired { upstream } => {
                                self.internal.push_after_merge = syncing;
                                self.command(Command::MergeInto(upstream));
                                return;
                            }
                            PullOutcome::FastForwarded { to } => {
                                self.notify_success(format!("Pulled — fast-forwarded to {to}"));
                            }
                            PullOutcome::UpToDate => self.notify_info("Already up to date".into()),
                        }
                        self.reload();
                    }
                    TransferDone::Fetched(outcome) => {
                        // One form per count (translations need them whole).
                        self.notify_success(match outcome.received_objects {
                            1 => format!("Fetched from {} · 1 object", outcome.remote),
                            n => format!("Fetched from {} · {n} objects", outcome.remote),
                        });
                        self.reload();
                    }
                    TransferDone::Pushed { outcome, branch } => {
                        let branch = branch.or_else(|| self.state.head_branch().map(|b| b.name.clone()));
                        match outcome {
                            PushOutcome::Pushed => self.notify_success(match branch {
                                Some(branch) => format!("Pushed {branch}"),
                                None => "Pushed".into(),
                            }),
                            // Rewritten history: only a force push lands, so ask first.
                            PushOutcome::NeedsForce => self.emit(Event::Prompt(Prompt::ForcePush { branch })),
                        }
                        self.reload();
                    }
                    TransferDone::PushedTag { tag, remote } => {
                        // Nothing local moved: no reload.
                        self.notify_success(format!("Pushed tag {tag} to {remote}"));
                    }
                }
            }
            TransferEvent::Done(Err(e)) => {
                self.state.transfer = None;
                self.close_credentials();
                self.internal.syncing = false;
                self.notify_error(e.to_string());
            }
        }
    }

    /// The transport ended: a credentials question still open is moot, so
    /// the front end's sheet closes (`PromptKind::Credentials`).
    fn close_credentials(&mut self) {
        if self.internal.credential.take().is_some() {
            self.emit(Event::PromptClosed(PromptKind::Credentials));
        }
    }

    // --- helpers ----------------------------------------------------------

    /// Open the repository at `path`. Asking for another repository than the
    /// one on screen (or already being opened) makes everything still in
    /// flight for the previous one stale (`repo_gen`): the last request wins,
    /// not the last load to finish.
    pub(super) fn open_repo(&mut self, path: PathBuf) {
        // A different repo starts fresh — don't carry the old page size.
        if self.state.repo_path.as_deref() != Some(path.as_path()) {
            self.state.graph_limit = PAGE;
        }
        let target = self.internal.opening.as_deref().or(self.state.repo_path.as_deref());
        if target != Some(path.as_path()) {
            self.internal.repo_gen += 1;
            self.end_opening_busy();
            self.internal.opening = Some(path.clone());
        }
        self.load_repo(path);
    }

    /// Clear the "Opening cloned repository…" line, if it is up.
    fn end_opening_busy(&mut self) {
        if std::mem::take(&mut self.internal.busy_opening) {
            self.state.busy = None;
        }
    }

    /// Read the open repository's working-tree status (`poll`: a poll, which
    /// doesn't stack up; else a re-read after an index op).
    fn read_status(&mut self, path: PathBuf, poll: bool) {
        self.internal.status_seq += 1;
        let (generation, seq) = (self.internal.repo_gen, self.internal.status_seq);
        self.blocking(move || {
            let result = git::repo::open(&path).and_then(|r| git::status::working_status(&r));
            Finished::WorkingTreePolled { generation, seq, poll, result }
        });
    }

    /// Load (or reload) the repository at `path`.
    pub(super) fn load_repo(&mut self, path: PathBuf) {
        let limit = self.state.graph_limit;
        let generation = self.internal.repo_gen;
        let filter = self.state.ref_filter_for(&path);
        self.blocking(move || {
            Finished::RepoLoaded(generation, load::repo_data(&path, limit, &filter).map(Box::new))
        });
    }

    /// Rebuild the graph alone, `graph_limit` commits deep, with the labels of
    /// the last full load — a "load more" needs nothing else (status, refs,
    /// stashes haven't moved). Without them yet, a full reload.
    fn load_graph_page(&mut self) {
        let (Some(path), Some(decorations)) = (self.open_path(), self.internal.decorations.clone()) else {
            self.reload();
            return;
        };
        let limit = self.state.graph_limit;
        let generation = self.internal.repo_gen;
        let filter = self.state.ref_filter_for(&path);
        let dirty = !self.state.status.is_clean();
        self.blocking(move || {
            Finished::GraphPage(generation, limit, load::graph_page(&path, &decorations, limit, dirty, &filter))
        });
    }

    /// Reload the currently open repository — or the one being opened: a
    /// load of the repo still on screen would be stale when it lands.
    fn reload(&mut self) {
        if let Some(path) = self.internal.opening.clone().or_else(|| self.open_path()) {
            self.load_repo(path);
        }
    }

    /// Re-check every repository of the active workspace, in parallel.
    pub(super) fn refresh_summaries(&mut self) {
        let repos = self.state.workspace().map(|ws| ws.repos.clone()).unwrap_or_default();
        for path in repos {
            self.summarize(path);
        }
    }

    /// Summarize one workspace repository (and read its changes while the
    /// side-by-side changes view is shown). The result stays keyed by the
    /// workspace's own path, whatever path git reports.
    fn summarize(&mut self, path: PathBuf) {
        if self.state.changes_shown {
            self.read_changes(path.clone());
        }
        self.blocking(move || {
            let result = git::summary::summarize(&path);
            Finished::SummaryLoaded(path, result)
        });
    }

    /// Read one workspace repository's changes in progress (`State::changes`).
    fn read_changes(&mut self, path: PathBuf) {
        self.blocking(move || {
            let result = git::changes::read(&path);
            Finished::ChangesLoaded(path, result)
        });
    }

    /// Run an operation that may conflict: `stop` leaves the conflicts to resolve, else `Prompt::Conflicts` asks the user.
    fn conflict_op(&mut self, op: ConflictOp, stop: bool) {
        let Some(path) = self.open_path() else { return };
        let identity = self.state.identity.clone();
        match op.clone() {
            ConflictOp::Merge(rev) => {
                self.state.busy = Some(format!("Merging {rev}…"));
                self.blocking(move || {
                    let result = git::merge::merge(&path, &rev, &identity, stop);
                    Finished::MergeDone(rev, result)
                });
            }
            ConflictOp::Rebase { autostash } => {
                let Some(plan) = self.state.rebase.clone() else { return };
                if self.state.rebase_running {
                    return;
                }
                self.state.rebase_running = true;
                self.blocking(move || {
                    Finished::RebaseDone(autostash, git::rebase::run(&path, &plan, &identity, autostash, stop))
                });
            }
            ConflictOp::CherryPick(oid) => {
                self.state.busy = Some("Cherry-picking…".into());
                let done = format!("Cherry-picked {}", git::short_hex(&oid));
                self.applied(path, op, done, move |path| {
                    git::repo::open(path).and_then(|repo| git::pick::cherry_pick(&repo, &oid, &identity, stop))
                });
            }
            ConflictOp::Revert(oid) => {
                self.state.busy = Some("Reverting…".into());
                let done = format!("Reverted {}", git::short_hex(&oid));
                self.applied(path, op, done, move |path| {
                    git::repo::open(path).and_then(|repo| git::pick::revert(&repo, &oid, &identity, stop))
                });
            }
            ConflictOp::ApplyStash { index, oid, pop } => {
                self.state.busy = Some(if pop { "Popping stash…" } else { "Applying stash…" }.into());
                let done = format!("{} stash@{{{index}}}", if pop { "Popped" } else { "Applied" });
                self.applied(path, op, done, move |path| git::stash::apply(path, index, &oid, pop, stop));
            }
        }
    }

    /// Run a cherry-pick, revert or stash apply by path; `done` is its success notice.
    fn applied<F>(&mut self, path: PathBuf, op: ConflictOp, done: String, f: F)
    where
        F: FnOnce(&Path) -> git::Result<Applied> + Send + 'static,
    {
        self.blocking(move || {
            let _writing = write_guard();
            Finished::Applied(op, done, f(&path))
        });
    }

    /// An operation stopped on conflicts: say so, then land on the first one once the reload lists it.
    fn stopped_on_conflicts(&mut self, files: usize) {
        let files = if files == 1 { "1 file".to_string() } else { format!("{files} files") };
        self.notify_info(format!("Stopped on conflicts in {files} — resolve them to go on"));
        self.emit(Event::Navigate(View::Changes));
        self.state.selection = Selection::WorkingTree;
        self.internal.open_first_conflict = true;
    }

    /// A rebase ran or went on; `retry` is what a conflict found up front would run again.
    fn rebase_done(&mut self, retry: Option<ConflictOp>, result: git::Result<RebaseRun>) {
        self.state.rebase_running = false;
        self.state.busy = None;
        match result {
            Ok(RebaseRun::Finished(outcome)) => {
                self.close_rebase_editor();
                // The rewritten commits replace the selection's oid.
                self.state.selection = Selection::None;
                self.state.set_details(None);
                self.clear_diff();
                // One form per count (translations need them whole).
                let commits = match outcome.commits {
                    1 => "1 commit".to_string(),
                    n => format!("{n} commits"),
                };
                let mut note = format!("Rebased {} — {commits}, now at {}", outcome.branch, outcome.new_tip);
                match outcome.skipped_empty {
                    0 => {}
                    1 => note.push_str(" (1 empty commit skipped)"),
                    n => note.push_str(&format!(" ({n} empty commits skipped)")),
                }
                self.notify_success(note);
                if outcome.stash == Some(AutoStashOutcome::SwitchedStashKept) {
                    self.notify_error("Restoring your local changes hit a conflict — they're saved in a stash.".into());
                }
                self.reload();
            }
            // The editor stays open: its plan is what a "resolve" runs again.
            Ok(RebaseRun::WouldConflict(files)) => {
                if let Some(op) = retry {
                    self.emit(Event::Prompt(Prompt::Conflicts { op, files }));
                }
            }
            Ok(RebaseRun::Stopped(files)) => {
                self.close_rebase_editor();
                self.clear_diff();
                self.stopped_on_conflicts(files);
                self.reload();
            }
            // Keep the editor open so the todo list can be adjusted and retried.
            Err(e) => self.notify_error(e.to_string()),
        }
    }

    fn close_rebase_editor(&mut self) {
        self.state.rebase = None;
        self.emit(Event::PromptClosed(PromptKind::RebaseEditor));
    }

    /// Run a blocking git mutation against the open repo, then signal completion.
    /// `done` is the notice shown on success; routine ops (staging) pass `None`.
    fn git_op<F>(&mut self, done: Option<String>, f: F)
    where
        F: FnOnce(&git2::Repository) -> git::Result<()> + Send + 'static,
    {
        self.run_op(done, AfterOp::Reload, f);
    }

    fn run_op<F>(&mut self, done: Option<String>, after: AfterOp, f: F)
    where
        F: FnOnce(&git2::Repository) -> git::Result<()> + Send + 'static,
    {
        let Some(path) = self.open_path() else { return };
        self.blocking(move || {
            let _writing = write_guard();
            let result = git::repo::open(&path).and_then(|repo| f(&repo));
            Finished::GitOpDone(done, after, result)
        });
    }

    /// Like `git_op` for index or working-file ops, re-reading only the status — all while an operation is in progress.
    fn index_op<F>(&mut self, done: Option<String>, f: F)
    where
        F: FnOnce(&git2::Repository) -> git::Result<()> + Send + 'static,
    {
        let after = if self.state.ongoing.is_some() { AfterOp::Reload } else { AfterOp::Status };
        self.run_op(done, after, f);
    }

    /// Like `git_op`, by path: libgit2 stash calls need a `&mut Repository`.
    fn path_op<F>(&mut self, done: Option<String>, f: F)
    where
        F: FnOnce(&Path) -> git::Result<()> + Send + 'static,
    {
        let Some(path) = self.open_path() else { return };
        self.blocking(move || {
            let _writing = write_guard();
            Finished::GitOpDone(done, AfterOp::Reload, f(&path))
        });
    }

    /// Untick amend, dropping its prefilled message unless it was edited.
    fn untick_amend(&mut self) {
        self.state.amend = false;
        if let Some(base) = self.state.amend_base.take() {
            self.emit(Event::Composer(ComposerEdit::ClearIf(base.message)));
        }
    }

    /// Read HEAD's message and pushed state for the amend checkbox.
    fn load_amend_base(&mut self) {
        let Some(path) = self.open_path() else { return };
        self.blocking(move || {
            Finished::AmendBaseLoaded(git::repo::open(&path).and_then(|repo| git::commit::amend_base(&repo)))
        });
    }

    fn load_diff(&mut self, request: DiffRequest) {
        let Some(path) = self.open_path() else { return };
        // Another file (or side): an editor still loading for the old one is stale.
        if self.state.diff_request.as_ref() != Some(&request) {
            self.internal.edit_gen += 1;
        }
        self.internal.diff_gen += 1;
        let generation = self.internal.diff_gen;
        self.state.diff_request = Some(request.clone());
        // A conflicted file opens the conflict resolver, not a diff.
        if let DiffRequest::Unstaged(rel) = &request
            && self.state.is_conflicted(rel)
        {
            let rel = rel.clone();
            self.state.diff_file = None;
            self.state.diff_rows.clear();
            self.state.diff_image = None;
            self.state.diff_rev += 1;
            self.blocking(move || {
                let result = git::repo::open(&path).and_then(|repo| git::merge::conflict_file(&repo, &rel));
                Finished::ConflictLoaded(generation, result)
            });
            return;
        }
        self.state.conflict = None;
        self.blocking(move || Finished::DiffLoaded(generation, load::diff(&path, request).map(|d| d.map(Box::new))));
    }

    fn clear_diff(&mut self) {
        // Loads still in flight answer a request that no longer stands.
        self.internal.diff_gen += 1;
        self.internal.edit_gen += 1;
        let s = &mut self.state;
        s.diff_highlight = None;
        s.conflict = None;
        s.diff_image = None;
        s.edit = None;
        s.diff_request = None;
        s.diff_file = None;
        s.diff_rows.clear();
        s.diff_rev += 1;
    }

    /// List the file browser's files (its open file is re-read once they land).
    fn list_files(&mut self) {
        let (Some(path), Some(files)) = (self.open_path(), &self.state.files) else { return };
        let source = files.source.clone();
        let status = self.state.status.clone();
        self.internal.files_gen += 1;
        let generation = self.internal.files_gen;
        self.blocking(move || {
            let result = git::repo::open(&path).and_then(|repo| git::tree::list(&repo, &source, &status));
            Finished::FilesListed(generation, result)
        });
    }

    /// Read `rel` from the file browser's source.
    fn read_file(&mut self, rel: String) {
        let (Some(path), Some(files)) = (self.open_path(), &self.state.files) else { return };
        let source = files.source.clone();
        self.internal.file_gen += 1;
        let generation = self.internal.file_gen;
        self.blocking(move || Finished::FileRead(generation, load::open_file(&path, &source, rel)));
    }

    /// A new file list: the open file is re-read where it still exists, dropped where it doesn't.
    fn files_listed(&mut self, paths: Vec<String>) {
        let Some(files) = self.state.files.as_mut() else { return };
        if *files.paths != paths {
            files.paths = Arc::new(paths);
            self.state.files_rev += 1;
        }
        let Some(rel) = files.open.as_ref().map(|o| o.path.clone()) else { return };
        if files.paths.binary_search(&rel).is_ok() {
            self.read_file(rel);
        } else {
            self.drop_open_file();
        }
    }

    fn drop_open_file(&mut self) {
        let Some(files) = self.state.files.as_mut() else { return };
        if files.open.take().is_some() {
            self.internal.file_gen += 1;
            self.state.file_rev += 1;
        }
    }

    /// The working tree moved: a file browser showing it re-lists (`relist`), else re-reads its open file.
    fn refresh_working_files(&mut self, relist: bool) {
        let Some(files) = self.state.files.as_ref().filter(|f| f.source == TreeSource::WorkingTree) else { return };
        let open = files.open.as_ref().map(|o| o.path.clone());
        if relist {
            self.list_files();
        } else if let Some(rel) = open {
            self.read_file(rel);
        }
    }

    fn close_files(&mut self) {
        // Loads still in flight answer a browser that no longer stands.
        self.internal.files_gen += 1;
        self.internal.file_gen += 1;
        if self.state.files.take().is_some() {
            self.state.files_rev += 1;
            self.state.file_rev += 1;
        }
    }

    /// Drop every piece of state tied to the open repository.
    fn close_repo(&mut self) {
        self.internal.repo_gen += 1;
        self.internal.opening = None;
        self.end_opening_busy();
        self.internal.git_identity = Identity::default();
        self.internal.decorations = None;
        let s = &mut self.state;
        s.repo_path = None;
        s.repo_key = None;
        s.watcher_ok = true;
        s.repo_info = None;
        s.branches.clear();
        s.status = Default::default();
        s.touch_status();
        s.set_graph(Default::default());
        s.tags.clear();
        s.stashes.clear();
        s.touch_refs();
        s.ongoing = None;
        s.graph_limit = PAGE;
        s.selection = Selection::None;
        s.set_details(None);
        s.amend = false;
        s.amend_base = None;
        self.refresh_identity();
        self.clear_diff();
        self.close_files();
        self.sync_forge_link();
        self.emit(Event::RepoClosed);
    }

    /// Recompute the effective commit identity. A complete workspace override
    /// wins over git config (repo or global), which wins over the saved default.
    pub(super) fn refresh_identity(&mut self) {
        let fallback = Identity {
            name: self.state.settings.author_name.clone(),
            email: self.state.settings.author_email.clone(),
        };
        self.state.identity = self
            .state
            .workspace()
            .and_then(|ws| ws.identity.clone())
            .filter(Identity::is_complete)
            .or_else(|| Some(self.internal.git_identity.clone()).filter(Identity::is_complete))
            .unwrap_or(fallback);
    }

    /// Add `path` to the active workspace (no-op if already there) and persist.
    /// Paths are canonicalized first: libgit2 reports symlink-resolved working
    /// directories, so a repo picked through a symlink would otherwise appear
    /// twice once opened. Returns the stored path when it was newly added.
    fn add_to_workspace(&mut self, path: PathBuf) -> Option<PathBuf> {
        let path = git::canonical(&path);
        let added = self.state.settings.active_mut().is_some_and(|ws| ws.add(path.clone()));
        if !added {
            return None;
        }
        self.state.settings.save();
        Some(path)
    }

    /// Change the open repository's branch filter, save it, and reload.
    fn update_ref_filter(&mut self, change: impl FnOnce(&mut git::graph::RefFilter)) {
        let Some(path) = self.open_path() else { return };
        let mut filter = self.state.ref_filter_for(&path);
        change(&mut filter);
        let key = git::canonical(&path);
        if filter.is_active() {
            self.state.settings.ref_filters.insert(key, filter);
        } else {
            self.state.settings.ref_filters.remove(&key);
        }
        self.state.settings.save();
        self.reload();
    }

    fn start_transfer(&mut self, label: &str) {
        self.state.transfer = Some(Transfer {
            label: label.to_string(),
            detail: "Starting…".to_string(),
            fraction: 0.0,
            indeterminate: true,
        });
    }

    fn transport(&mut self, events: impl futures::Stream<Item = TransferEvent> + Send + 'static) {
        use futures::StreamExt;
        self.spawn(Effect::stream(events.map(|e| Finished::Transfer(e).into())));
    }

    fn begin_clone(&mut self, url: String) {
        // Clone into ~/Documents/Squirken/<name> (or next to the cwd).
        let base = directories::UserDirs::new()
            .and_then(|d| d.document_dir().map(|p| p.to_path_buf()))
            .unwrap_or_else(|| std::env::current_dir().unwrap_or_default());
        // Last non-empty path segment, tolerating a trailing slash and `.git`.
        let name = url.trim_end_matches('/').rsplit('/').next().unwrap_or("").trim_end_matches(".git");
        let name = if name.is_empty() { "repository" } else { name };
        let dest = base.join("Squirken").join(name);
        self.start_transfer("Cloning");
        self.transport(transfer::clone_op(url, dest));
    }

    /// Fan a fetch or pull out over the active workspace's repositories. Pulls
    /// skip repos with local changes or commits (a fast-forward-only pull either
    /// can't apply or would touch a dirty tree) and repos with nothing to pull.
    fn start_bulk(&mut self, kind: BulkKind) {
        if self.state.bulk.is_some() {
            return;
        }
        let Some(ws) = self.state.workspace() else { return };
        let targets: Vec<PathBuf> = ws
            .repos
            .iter()
            .filter(|p| match kind {
                BulkKind::Fetch => p.exists(),
                BulkKind::Pull => self.state.pullable(p),
            })
            .cloned()
            .collect();
        if targets.is_empty() {
            self.notify_info(match kind {
                BulkKind::Fetch => "No repositories to fetch".into(),
                BulkKind::Pull => "Nothing to pull".into(),
            });
            return;
        }
        // `bulk` drives its own activity line: `busy` may be another op's.
        self.state.bulk = Some(BulkOp { kind, pending: targets.len(), done: 0, failures: Vec::new() });
        let prune = self.state.settings.fetch.prune;
        for path in targets {
            self.blocking(move || {
                let quiet = |_| {};
                // Fanned-out ops never prompt: remembered credentials only.
                let prompt = transfer::stored_prompt();
                let result = match kind {
                    BulkKind::Fetch => git::remote::fetch(&path, None, prune, &quiet, &prompt).map(|_| ()),
                    BulkKind::Pull => git::remote::pull(&path, None, None, prune, &quiet, &prompt).and_then(|o| match o {
                        PullOutcome::MergeRequired { .. } => Err(GitError::Message("needs a merge".into())),
                        _ => Ok(()),
                    }),
                };
                Finished::BulkDone(path, result)
            });
        }
    }
}

/// Create a branch at `target`, or at HEAD when `None`.
fn create_branch(repo: &git2::Repository, name: &str, target: Option<&str>) -> Result<(), GitError> {
    match target {
        Some(rev) => git::branch::create_at(repo, name, rev),
        None => git::branch::create(repo, name),
    }
}

/// Whether two branch lists are the same (`BranchInfo` has no `PartialEq`).
fn same_branches(a: &[git::branch::BranchInfo], b: &[git::branch::BranchInfo]) -> bool {
    a.len() == b.len()
        && a.iter().zip(b).all(|(x, y)| {
            x.name == y.name
                && x.kind == y.kind
                && x.is_head == y.is_head
                && x.ahead == y.ahead
                && x.behind == y.behind
                && x.target == y.target
        })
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

/// Held by a git write for as long as it runs. Each one is its own effect
/// on the blocking pool, so several sent together (a folder's files staged
/// one by one) would otherwise run at once: libgit2 then fails on the index
/// lock ("the index is locked"), or one write overwrites another's entry.
/// One at a time, in the process: the writes are short.
fn write_guard() -> std::sync::MutexGuard<'static, ()> {
    static WRITING: std::sync::Mutex<()> = std::sync::Mutex::new(());
    WRITING.lock().unwrap_or_else(std::sync::PoisonError::into_inner)
}
