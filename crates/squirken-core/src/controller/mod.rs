//! The headless controller: owns the domain state and orchestrates git work,
//! independent of any UI toolkit.
//!
//! A front end owns one `Core` and feeds it `CoreMsg`s. `update` is
//! synchronous and never blocks: it mutates `State`, and returns an `Update`
//! holding `Event`s to react to (notices, navigation, prompts…) and `Effect`s
//! — streams of background work (git on tokio's blocking pool, transports on
//! their own thread) whose items must be fed back into `update`. The FFI
//! driver (`squirken-ffi`) spawns them on its tokio runtime.
//!
//! The controller keeps no UI state: form buffers, confirmations the UI asks
//! on its own, scroll positions and the commit message text live in the front
//! end. When the controller needs an answer (a blocked checkout, credentials,
//! a rejected push) it emits a `Prompt` and waits for the answering command.

mod actions;
mod command;
mod handlers;
mod load;
mod ops;
mod pulls;
mod repo;
mod state;
mod transport;
mod view;
#[cfg(test)]
mod tests;

use std::collections::HashMap;
use std::future::Future;
use std::path::PathBuf;
use std::pin::Pin;

use futures::{Stream, stream};

pub use command::{
    AutoStashTarget, Command, Completion, ComposerEdit, ConflictOp, CoreMsg, Event, IconChoice, NoticeKind, Prompt,
    PromptKind,
};
pub use load::{LoadedDiff, RepoData};
pub use state::{
    Actions, BulkKind, BulkOp, DiffRequest, EditSession, FileBrowser, ForgeConn, ImageDiff, ImageVersion, NewGraph, OpenFile,
    Pulls, Selection, State, Transfer, UpdateState, View, repo_display_name,
};

use crate::git::repo::Identity;
use crate::settings::Settings;
use crate::transfer::CredentialAsk;
use command::Finished;

/// Initial number of commits laid out; grows as the user scrolls.
pub const PAGE: usize = 1000;

/// Background work: a stream of messages to feed back into `Core::update`.
pub struct Effect(Pin<Box<dyn Stream<Item = CoreMsg> + Send>>);

impl Effect {
    fn future(f: impl Future<Output = CoreMsg> + Send + 'static) -> Self {
        Effect(Box::pin(stream::once(f)))
    }

    /// Run a blocking closure (git work) on tokio's blocking pool; a panic
    /// comes back as `Finished::WorkerPanicked` instead of killing the task.
    fn blocking(f: impl FnOnce() -> CoreMsg + Send + 'static) -> Self {
        Self::future(async move {
            crate::runtime::try_blocking(f)
                .await
                .unwrap_or_else(|e| CoreMsg::Finished(Completion(Finished::WorkerPanicked(e))))
        })
    }

    fn stream(s: impl Stream<Item = CoreMsg> + Send + 'static) -> Self {
        Effect(Box::pin(s))
    }

    /// The messages this effect produces. Must be polled on a tokio runtime.
    pub fn into_stream(self) -> Pin<Box<dyn Stream<Item = CoreMsg> + Send>> {
        self.0
    }
}

impl std::fmt::Debug for Effect {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("Effect")
    }
}

/// What one `update` produced.
#[derive(Debug, Default)]
pub struct Update {
    pub events: Vec<Event>,
    pub effects: Vec<Effect>,
}

/// Bookkeeping front ends never see.
#[derive(Default)]
struct Internal {
    /// Bumps whenever the open repo is closed or another one is asked for,
    /// so work started for the previous one is recognized as stale when it
    /// lands (loads, polls, graph pages).
    repo_gen: u64,
    /// The repository an `OpenRepo` asked for, until it loads (or fails): a
    /// reload in the meantime targets it, not the repo still on screen.
    opening: Option<PathBuf>,
    /// `busy` holds the "Opening cloned repository…" line, which only the
    /// open it announces (or its cancellation) clears.
    busy_opening: bool,
    /// Bumped by every diff load and by `clear_diff`: a `DiffLoaded` /
    /// `ConflictLoaded` answering an older request is dropped.
    diff_gen: u64,
    /// Bumped when the file on screen changes, the diff is cleared or the
    /// edit cancelled: an `EditLoaded` for an older one is dropped.
    edit_gen: u64,
    /// Bumped by every file browser listing, and when it closes: an older `FilesListed` is dropped.
    files_gen: u64,
    /// Bumped by every file browser read, and when its file closes: an older `FileRead` is dropped.
    file_gen: u64,
    /// The `repo_gen` the last question about a repository (`Prompt::AutoStash`, `ForcePush`, `Conflicts`, `RebaseEditor`) was asked in: its answer acts only on that repository.
    prompt_gen: u64,
    /// Bumped when the forge link (account or repository) changes: older pull request and actions work is dropped.
    forge_gen: u64,
    /// Hosting tokens by account id, read from the keychain once (dropped on disconnect or when refused).
    forge_tokens: HashMap<String, String>,
    /// Sequence of the last pull request listing asked, open then closed: an older one landing late is dropped.
    pulls_seq: [u64; 2],
    /// Sequence of the last workflows and runs listings asked.
    workflows_seq: u64,
    runs_seq: u64,
    /// Sequence of working-tree status reads; the last applied one, so an
    /// older read landing late doesn't overwrite a newer status.
    status_seq: u64,
    status_applied: u64,
    /// A working-tree poll is in flight (slow repos don't stack them up).
    polling: bool,
    /// Identity read from the open repo's git config.
    git_identity: Identity,
    /// A Sync's pull turned into a merge: push once it completes cleanly.
    push_after_merge: bool,
    /// An operation just stopped on conflicts: open the first one after the reload.
    open_first_conflict: bool,
    /// The running pull was started by Sync (its completion may chain a push).
    syncing: bool,
    /// The paused transport's credential question, until answered.
    credential: Option<CredentialAsk>,
    /// The open repo's ref labels by commit, from its last full load: a
    /// "load more" rebuilds the graph with them instead of reloading
    /// everything (refs only change through a full reload).
    decorations: Option<std::sync::Arc<load::Decorations>>,
}

pub struct Core {
    state: State,
    internal: Internal,
    out: Update,
}

impl std::ops::Deref for Core {
    type Target = State;

    fn deref(&self) -> &State {
        &self.state
    }
}

impl Drop for Core {
    fn drop(&mut self) {
        // Never leave a transport thread blocked on a question nobody can answer.
        if let Some(ask) = self.internal.credential.take() {
            ask.answer(None);
        }
    }
}

impl Core {
    /// Load the settings and open the active workspace's most recent repo.
    pub fn new() -> (Core, Update) {
        let mut settings = Settings::load();
        settings.ensure_workspace();
        Self::with_settings(settings)
    }

    /// Start from the given settings (tests, or a front end with its own store).
    pub fn with_settings(settings: Settings) -> (Core, Update) {
        let identity = Identity {
            name: settings.author_name.clone(),
            email: settings.author_email.clone(),
        };
        let state = State {
            forges: settings.forge_accounts.iter().cloned().map(ForgeConn::new).collect(),
            settings,
            summaries: Default::default(),
            bulk: None,
            changes: Default::default(),
            changes_shown: false,
            changes_revs: Default::default(),
            changes_dropped: 0,
            repo_path: None,
            repo_info: None,
            identity,
            branches: Vec::new(),
            status: Default::default(),
            graph: Default::default(),
            graph_limit: PAGE,
            tags: Vec::new(),
            stashes: Vec::new(),
            worktrees: Vec::new(),
            ongoing: None,
            conflict: None,
            selection: Selection::None,
            commit_details: None,
            diff_request: None,
            diff_file: None,
            diff_rows: Default::default(),
            diff_image: None,
            diff_highlight: None,
            edit: None,
            files: None,
            pulls: None,
            actions: None,
            amend: false,
            amend_base: None,
            rebase: None,
            rebase_running: false,
            transfer: None,
            busy: None,
            forge_connecting: false,
            update: UpdateState::Idle,
            update_release: None,
            update_app: crate::update::installable_app(),
            window_focused: true,
            watcher_ok: true,
            revision: 0,
            graph_rev: 0,
            diff_rev: 0,
            refs_rev: 0,
            status_rev: 0,
            details_rev: 0,
            changes_rev: 0,
            files_rev: 0,
            file_rev: 0,
            pulls_rev: 0,
            pull_rev: 0,
            actions_rev: 0,
            run_rev: 0,
            graph_prefix: (0, 0),
            repo_key: None,
        };
        let mut core = Core { state, internal: Internal::default(), out: Update::default() };
        core.refresh_identity();

        // Auto-open the active workspace's most recent repo, landing straight in
        // its history; with nothing to open, start on the workspace overview.
        match core.state.settings.last_repo_in_active() {
            Some(path) => {
                core.emit(Event::Navigate(View::History));
                core.open_repo(path);
            }
            None => core.emit(Event::Navigate(View::Overview)),
        }
        core.refresh_summaries();
        let update = std::mem::take(&mut core.out);
        (core, update)
    }

    /// Handle one message. Never blocks.
    pub fn update(&mut self, msg: impl Into<CoreMsg>) -> Update {
        match msg.into() {
            CoreMsg::Command(command) => self.command(command),
            CoreMsg::Finished(Completion(done)) => self.done(done),
        }
        self.state.revision += 1;
        std::mem::take(&mut self.out)
    }

    // --- output -----------------------------------------------------------

    fn emit(&mut self, event: Event) {
        self.out.events.push(event);
    }

    fn spawn(&mut self, effect: Effect) {
        self.out.effects.push(effect);
    }

    fn blocking(&mut self, f: impl FnOnce() -> Finished + Send + 'static) {
        self.spawn(Effect::blocking(move || f().into()));
    }

    fn notify_success(&mut self, message: String) {
        self.emit(Event::Notify(NoticeKind::Success, message));
    }

    fn notify_info(&mut self, message: String) {
        self.emit(Event::Notify(NoticeKind::Info, message));
    }

    fn notify_error(&mut self, message: String) {
        self.emit(Event::Notify(NoticeKind::Error, message));
    }

    /// Save the settings, saying so when they couldn't be written.
    fn save_settings(&mut self) {
        if let Err(e) = self.state.settings.save() {
            self.notify_error(format!("Couldn't save the settings: {e}"));
        }
    }

    /// The open repository's path, if any — none while another one opens: work started then would land on the wrong one.
    fn open_path(&self) -> Option<PathBuf> {
        match self.internal.opening {
            Some(_) => None,
            None => self.state.repo_path.clone(),
        }
    }
}
