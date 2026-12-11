//! The open repository's lifecycle: open, load, reload, status, summaries and closing.

use std::path::PathBuf;

use crate::git::repo::Identity;
use crate::git;

use super::command::{ComposerEdit, Finished, Event, Prompt, PromptKind};
use super::state::{DiffRequest, Selection};
use super::{Core, PAGE, load};

impl Core {
    pub(super) fn repo_loaded(&mut self, data: load::RepoData) {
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
            self.save_settings();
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
        if self.state.worktrees != data.worktrees {
            self.state.worktrees = data.worktrees;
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
            self.leave_repo();
            self.internal.opening = Some(path.clone());
        }
        self.load_repo(path);
    }

    /// Another repository is asked for, or none: work still in flight for this one becomes stale (`repo_gen`), its rebase editor closes.
    pub(super) fn leave_repo(&mut self) {
        self.internal.repo_gen += 1;
        self.end_opening_busy();
        if self.state.rebase.take().is_some() {
            self.emit(Event::PromptClosed(PromptKind::RebaseEditor));
        }
    }

    /// Whether work started at `generation` was for the repository still open.
    pub(super) fn is_open_gen(&self, generation: u64) -> bool {
        generation == self.internal.repo_gen
    }

    /// Ask about the repository of `generation`, unless another one opened meanwhile; the answer acts only on it (`answers_open_repo`).
    pub(super) fn prompt(&mut self, generation: u64, prompt: Prompt) {
        if !self.is_open_gen(generation) {
            self.notify_info("A question about a repository that is no longer open was skipped.".into());
            return;
        }
        self.internal.prompt_gen = generation;
        self.emit(Event::Prompt(prompt));
    }

    /// Whether the answer to the last `prompt` may act: the repository it was about must still be the one open.
    pub(super) fn answers_open_repo(&mut self) -> bool {
        let open = self.is_open_gen(self.internal.prompt_gen);
        if !open {
            self.notify_info("That question was about a repository that is no longer open.".into());
        }
        open
    }

    /// Clear the "Opening cloned repository…" line, if it is up.
    pub(super) fn end_opening_busy(&mut self) {
        if std::mem::take(&mut self.internal.busy_opening) {
            self.state.busy = None;
        }
    }

    /// Read the open repository's working-tree status (`poll`: a poll, which
    /// doesn't stack up; else a re-read after an index op).
    pub(super) fn read_status(&mut self, path: PathBuf, poll: bool) {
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
        let base = self.state.graph_base();
        self.blocking(move || {
            Finished::RepoLoaded(generation, load::repo_data(&path, limit, &filter, &base).map(Box::new))
        });
    }

    /// Rebuild the graph alone, `graph_limit` commits deep, with the labels of
    /// the last full load — a "load more" needs nothing else (status, refs,
    /// stashes haven't moved). Without them yet, a full reload.
    pub(super) fn load_graph_page(&mut self) {
        let (Some(path), Some(decorations)) = (self.open_path(), self.internal.decorations.clone()) else {
            self.reload();
            return;
        };
        let limit = self.state.graph_limit;
        let generation = self.internal.repo_gen;
        let filter = self.state.ref_filter_for(&path);
        let dirty = !self.state.status.is_clean();
        let base = self.state.graph_base();
        self.blocking(move || {
            Finished::GraphPage(generation, limit, load::graph_page(&path, &decorations, limit, dirty, &filter, &base))
        });
    }

    /// Reload the currently open repository — or the one being opened: a
    /// load of the repo still on screen would be stale when it lands.
    pub(super) fn reload(&mut self) {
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
    pub(super) fn summarize(&mut self, path: PathBuf) {
        if self.state.changes_shown {
            self.read_changes(path.clone());
        }
        self.blocking(move || {
            let result = git::summary::summarize(&path);
            Finished::SummaryLoaded(path, result)
        });
    }

    /// Read one workspace repository's changes in progress (`State::changes`).
    pub(super) fn read_changes(&mut self, path: PathBuf) {
        self.blocking(move || {
            let result = git::changes::read(&path);
            Finished::ChangesLoaded(path, result)
        });
    }

    /// Drop every piece of state tied to the open repository.
    pub(super) fn close_repo(&mut self) {
        self.leave_repo();
        self.internal.opening = None;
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
        s.clear_graph();
        s.tags.clear();
        s.stashes.clear();
        s.worktrees.clear();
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
    pub(super) fn add_to_workspace(&mut self, path: PathBuf) -> Option<PathBuf> {
        let path = git::canonical(&path);
        let added = self.state.settings.active_mut().is_some_and(|ws| ws.add(path.clone()));
        if !added {
            return None;
        }
        self.save_settings();
        Some(path)
    }

    /// Change the open repository's branch filter, save it, and reload.
    pub(super) fn update_ref_filter(&mut self, change: impl FnOnce(&mut git::graph::RefFilter)) {
        let Some(path) = self.open_path() else { return };
        let mut filter = self.state.ref_filter_for(&path);
        change(&mut filter);
        let key = git::canonical(&path);
        if filter.is_active() {
            self.state.settings.ref_filters.insert(key, filter);
        } else {
            self.state.settings.ref_filters.remove(&key);
        }
        self.save_settings();
        self.reload();
    }
}

/// Whether two branch lists are the same (`BranchInfo` has no `PartialEq`).
pub(super) fn same_branches(a: &[git::branch::BranchInfo], b: &[git::branch::BranchInfo]) -> bool {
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
