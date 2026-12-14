//! Git operations run off the UI thread: index writes, conflict-prone ops and rebases.

use std::path::{Path, PathBuf};

use crate::git::merge::Applied;
use crate::git::rebase::{RebaseOutcome, RebaseRun};
use crate::git::stash::AutoStashOutcome;
use crate::git::{self, GitError};

use super::command::{AfterOp, ComposerEdit, ConflictOp, Finished, Event, Prompt, PromptKind};
use super::state::{Selection, View};
use super::Core;

impl Core {
    /// Run an operation that may conflict: `stop` leaves the conflicts to resolve, else `Prompt::Conflicts` asks the user.
    pub(super) fn conflict_op(&mut self, op: ConflictOp, stop: bool) {
        let Some(path) = self.open_path() else { return };
        let identity = self.state.identity.clone();
        let generation = self.internal.repo_gen;
        match op.clone() {
            ConflictOp::Merge(rev) => {
                self.state.busy = Some(format!("Merging {rev}…"));
                self.blocking(move || {
                    let result = git::merge::merge(&path, &rev, &identity, stop);
                    Finished::MergeDone(generation, rev, result)
                });
            }
            ConflictOp::Rebase { autostash } => {
                let Some(plan) = self.state.rebase.clone() else { return };
                if self.state.rebase_running {
                    return;
                }
                self.state.rebase_running = true;
                self.blocking(move || {
                    let result = git::rebase::run(&path, &plan, &identity, autostash, stop);
                    Finished::RebaseDone(generation, ConflictOp::Rebase { autostash }, result)
                });
            }
            ConflictOp::CherryPick(oid) => {
                self.state.busy = Some("Cherry-picking…".into());
                let done = format!("Cherry-picked {}", git::short_hex(&oid));
                self.applied(path, op, done, move |path| {
                    git::repo::open(path).and_then(|repo| git::pick::cherry_pick(&repo, &oid, &identity, stop))
                });
            }
            ConflictOp::CherryPickCommits(oids) => {
                if self.state.rebase_running {
                    return;
                }
                self.state.rebase_running = true;
                self.state.busy = Some("Cherry-picking…".into());
                self.blocking(move || {
                    let _writing = write_guard();
                    let plan = git::repo::open(&path).and_then(|repo| git::rebase::pick_plan(&repo, &oids));
                    let result = plan.and_then(|plan| git::rebase::run(&path, &plan, &identity, true, stop));
                    Finished::RebaseDone(generation, ConflictOp::CherryPickCommits(oids), result)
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
    pub(super) fn applied<F>(&mut self, path: PathBuf, op: ConflictOp, done: String, f: F)
    where
        F: FnOnce(&Path) -> git::Result<Applied> + Send + 'static,
    {
        let generation = self.internal.repo_gen;
        self.blocking(move || {
            let _writing = write_guard();
            Finished::Applied(generation, op, done, f(&path))
        });
    }

    /// An operation stopped on conflicts: say so, then land on the first one once the reload lists it (its repository still open).
    pub(super) fn stopped_on_conflicts(&mut self, generation: u64, files: usize) {
        let files = if files == 1 { "1 file".to_string() } else { format!("{files} files") };
        self.notify_info(format!("Stopped on conflicts in {files} — resolve them to go on"));
        if !self.is_open_gen(generation) {
            return;
        }
        self.emit(Event::Navigate(View::Changes));
        self.state.selection = Selection::WorkingTree;
        self.internal.open_first_conflict = true;
    }

    /// A rebase ran or went on; `retry` is what a conflict found up front would run again.
    pub(super) fn rebase_done(&mut self, generation: u64, retry: Option<ConflictOp>, result: git::Result<RebaseRun>) {
        self.state.rebase_running = false;
        self.state.busy = None;
        let current = self.is_open_gen(generation);
        match result {
            Ok(RebaseRun::Finished(outcome)) => {
                // The rewritten commits replace the selection's oid (picks rewrite nothing).
                if current && !outcome.picks {
                    self.close_rebase_editor();
                    self.state.selection = Selection::None;
                    self.state.set_details(None);
                    self.clear_diff();
                }
                self.notify_success(finished_note(&outcome));
                if outcome.stash == Some(AutoStashOutcome::SwitchedStashKept) {
                    self.notify_error("Restoring your local changes hit a conflict — they're saved in a stash.".into());
                }
                self.reload();
            }
            // The editor stays open: its plan is what a "resolve" runs again.
            Ok(RebaseRun::WouldConflict(files)) => {
                if let Some(op) = retry {
                    self.prompt(generation, Prompt::Conflicts { op, files });
                }
            }
            Ok(RebaseRun::Stopped(files)) => {
                if current {
                    self.close_rebase_editor();
                    self.clear_diff();
                }
                self.stopped_on_conflicts(generation, files);
                self.reload();
            }
            // Keep the editor open so the todo list can be adjusted and retried.
            Err(e) => self.notify_error(e.to_string()),
        }
    }

    pub(super) fn close_rebase_editor(&mut self) {
        self.state.rebase = None;
        self.emit(Event::PromptClosed(PromptKind::RebaseEditor));
    }

    /// Run a blocking git mutation against the open repo, then signal completion.
    /// `done` is the notice shown on success; routine ops (staging) pass `None`.
    pub(super) fn git_op<F>(&mut self, done: Option<String>, f: F)
    where
        F: FnOnce(&git2::Repository) -> git::Result<()> + Send + 'static,
    {
        self.run_op(done, AfterOp::Reload, f);
    }

    pub(super) fn run_op<F>(&mut self, done: Option<String>, after: AfterOp, f: F)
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
    pub(super) fn index_op<F>(&mut self, done: Option<String>, f: F)
    where
        F: FnOnce(&git2::Repository) -> git::Result<()> + Send + 'static,
    {
        let after = if self.state.ongoing.is_some() { AfterOp::Reload } else { AfterOp::Status };
        self.run_op(done, after, f);
    }

    /// Like `git_op`, by path: libgit2 stash calls need a `&mut Repository`.
    pub(super) fn path_op<F>(&mut self, done: Option<String>, f: F)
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
    pub(super) fn untick_amend(&mut self) {
        self.state.amend = false;
        if let Some(base) = self.state.amend_base.take() {
            self.emit(Event::Composer(ComposerEdit::ClearIf(base.message)));
        }
    }

    /// Read HEAD's message and pushed state for the amend checkbox.
    pub(super) fn load_amend_base(&mut self) {
        let Some(path) = self.open_path() else { return };
        self.blocking(move || {
            Finished::AmendBaseLoaded(git::repo::open(&path).and_then(|repo| git::commit::amend_base(&repo)))
        });
    }
}

/// The notice of a rebase or of commits cherry-picked together.
fn finished_note(outcome: &RebaseOutcome) -> String {
    if outcome.picks && outcome.commits == 0 {
        return format!("Nothing to cherry-pick — {} already has these changes", outcome.branch);
    }
    // One form per count (translations need them whole).
    let commits = match outcome.commits {
        1 => "1 commit".to_string(),
        n => format!("{n} commits"),
    };
    let mut note = if outcome.picks {
        format!("Cherry-picked {commits} onto {}, now at {}", outcome.branch, outcome.new_tip)
    } else {
        format!("Rebased {} — {commits}, now at {}", outcome.branch, outcome.new_tip)
    };
    match outcome.skipped_empty {
        0 => {}
        1 => note.push_str(" (1 empty commit skipped)"),
        n => note.push_str(&format!(" ({n} empty commits skipped)")),
    }
    note
}

/// Held by a git write for as long as it runs. Each one is its own effect
/// on the blocking pool, so several sent together (a folder's files staged
/// one by one) would otherwise run at once: libgit2 then fails on the index
/// lock ("the index is locked"), or one write overwrites another's entry.
/// One at a time, in the process: the writes are short.
pub(super) fn write_guard() -> std::sync::MutexGuard<'static, ()> {
    static WRITING: std::sync::Mutex<()> = std::sync::Mutex::new(());
    WRITING.lock().unwrap_or_else(std::sync::PoisonError::into_inner)
}

/// Create a branch at `target`, or at HEAD when `None`.
pub(super) fn create_branch(repo: &git2::Repository, name: &str, target: Option<&str>) -> Result<(), GitError> {
    match target {
        Some(rev) => git::branch::create_at(repo, name, rev),
        None => git::branch::create(repo, name),
    }
}
