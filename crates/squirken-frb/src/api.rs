//! The API Flutter sees: one opaque `CoreHandle`, the `Ffi*` records of
//! `squirken_ffi`, and a `CoreSignal` stream that carries the listener's callbacks.

use std::sync::Arc;

use flutter_rust_bridge::frb;
pub use squirken_ffi::{
    FfiCommand, FfiCommitDetails, FfiConflictFile, FfiDiff, FfiDiffLayout, FfiEvent, FfiGraphPage, FfiRefs, FfiSnapshot,
    FfiStatus, SquirkenCore,
};

use crate::Forward;
use crate::frb_generated::StreamSink;

/// What the core tells the front end, in order.
pub enum CoreSignal {
    /// The state changed: pull `snapshot()`, and what its revisions say moved.
    Change { revision: u64, graph_rev: u64, diff_rev: u64 },
    Event(FfiEvent),
}

/// The Squirken core, as seen from Dart.
#[frb(opaque)]
pub struct CoreHandle {
    core: Arc<SquirkenCore>,
    forward: Arc<Forward>,
}

impl CoreHandle {
    /// Load the shared settings (the same file as the macOS app) and reopen
    /// the active workspace's last repository. Subscribe to `signals()`
    /// right away: what happens until then is buffered.
    #[frb(sync)]
    #[allow(clippy::new_without_default)] // built from Dart only
    pub fn new() -> CoreHandle {
        let forward = Arc::new(Forward::default());
        CoreHandle { core: SquirkenCore::new(forward.clone()), forward }
    }

    /// A core on in-memory settings (one fresh default workspace, never
    /// saved): for tests and measurements — the user's settings file is
    /// neither read nor written.
    #[frb(sync)]
    pub fn ephemeral() -> CoreHandle {
        let forward = Arc::new(Forward::default());
        let core = SquirkenCore::start(forward.clone(), || {
            let mut settings = squirken_core::settings::Settings::default();
            settings.ensure_workspace();
            squirken_core::controller::Core::with_settings(settings)
        });
        CoreHandle { core, forward }
    }

    /// Every change and event, in order (one subscriber: a new call replaces
    /// the previous stream).
    #[frb(sync)]
    pub fn signals(&self, sink: StreamSink<CoreSignal>) {
        self.forward.attach(sink);
    }

    /// Send a command. Returns at once: its effects run in the background and
    /// report through the signal stream.
    #[frb(sync)]
    pub fn send(&self, command: FfiCommand) {
        self.core.send(command);
    }

    /// Everything cheap — pulled on every change; the long lists come from their own getters.
    #[frb(sync)]
    pub fn snapshot(&self) -> FfiSnapshot {
        self.core.snapshot()
    }

    /// The branches, tags and stashes — pulled when `refs_rev` moves.
    #[frb(sync)]
    pub fn refs(&self) -> FfiRefs {
        self.core.refs()
    }

    /// The working tree's status — pulled when `status_rev` moves.
    #[frb(sync)]
    pub fn status(&self) -> FfiStatus {
        self.core.status()
    }

    /// The selected commit's details — pulled when `details_rev` moves.
    #[frb(sync)]
    pub fn commit_details(&self) -> Option<FfiCommitDetails> {
        self.core.commit_details()
    }

    /// The conflicted file on screen — pulled when `diff_rev` moves.
    #[frb(sync)]
    pub fn conflict(&self) -> Option<FfiConflictFile> {
        self.core.conflict()
    }

    /// The graph rows that changed since revision `known_rev` (all of them
    /// if `known_rev` isn't the previous one) — pulled when `graph_rev`
    /// moves, built off the UI isolate; see `SquirkenCore::graph_since`.
    pub fn graph_since(&self, known_rev: u64) -> FfiGraphPage {
        self.core.graph_since(known_rev)
    }

    /// The diff on screen in `layout`, if one is loaded.
    pub fn diff(&self, layout: FfiDiffLayout) -> Option<FfiDiff> {
        self.core.diff(layout)
    }

    /// The workspace's changes that moved since `known_rev`, built off the UI isolate.
    pub fn workspace_changes_since(&self, known_rev: u64) -> squirken_ffi::FfiChangesUpdate {
        self.core.workspace_changes_since(known_rev)
    }

    /// The file browser's file paths — pulled when `files_rev` moves.
    pub fn files_list(&self) -> Vec<String> {
        self.core.files_list()
    }

    /// The file open in the file browser — pulled when `file_rev` moves.
    pub fn open_file(&self) -> Option<squirken_ffi::FfiFileView> {
        self.core.open_file()
    }

    /// A page of the open file's lines.
    pub fn file_lines(&self, start: u32, count: u32) -> Vec<squirken_ffi::FfiFileLine> {
        self.core.file_lines(start, count)
    }

    /// The open pull requests, or the merged and closed ones — pulled when `pulls_rev` moves.
    pub fn pull_requests(&self, closed: bool) -> Vec<squirken_ffi::FfiPullRequest> {
        self.core.pull_requests(closed)
    }

    /// The detail of the pull request shown — pulled when `pull_rev` moves.
    pub fn pull_detail(&self) -> Option<squirken_ffi::FfiPullDetail> {
        self.core.pull_detail()
    }

    /// The active workflows — pulled when `actions_rev` moves.
    pub fn workflows(&self) -> Vec<squirken_ffi::FfiWorkflow> {
        self.core.workflows()
    }

    /// The latest runs — pulled when `actions_rev` moves.
    pub fn workflow_runs(&self) -> Vec<squirken_ffi::FfiWorkflowRun> {
        self.core.workflow_runs()
    }

    /// The jobs of the run shown — pulled when `run_rev` moves.
    pub fn run_detail(&self) -> Option<squirken_ffi::FfiRunDetail> {
        self.core.run_detail()
    }

    /// The edited file's starting text.
    #[frb(sync)]
    pub fn edit_text(&self) -> Option<String> {
        self.core.edit_text()
    }

    /// The syntax spans of the editor's `text` (UTF-16 offsets), computed off the UI isolate.
    pub fn edit_spans(&self, text: String) -> Vec<squirken_ffi::FfiSpan> {
        self.core.edit_spans(&text)
    }

    /// Graph lane colors as 0xRRGGBB, indexed by `FfiParentLink.color % len`.
    #[frb(sync)]
    pub fn lane_colors(&self) -> Vec<u32> {
        self.core.lane_colors()
    }

    /// `[row height, lane width]` of the graph layout, in points.
    #[frb(sync)]
    pub fn graph_metrics(&self) -> Vec<f32> {
        self.core.graph_metrics()
    }
}

/// The local branch a remote branch checks out as (`origin/feature` → `feature`).
#[frb(sync)]
pub fn local_name_for_remote(remote: String) -> String {
    squirken_ffi::local_name_for_remote(remote)
}

#[frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}
