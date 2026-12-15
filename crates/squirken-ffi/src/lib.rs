//! The driver of the Squirken core and the records a front end reads.
//!
//! `SquirkenCore` drives a `controller::Core`: it owns a tokio runtime, runs
//! the core's effects on it and feeds their messages back into `update`, and
//! runs the filesystem watcher for the open repository. The bridge
//! (`squirken-frb`, for Flutter) sends `FfiCommand`s, registers a
//! `CoreListener` told when the state changed (`on_change`) and what happened
//! (`on_event`), and pulls what it shows: `snapshot()` (cheap, every change),
//! `graph_since()` / `diff()` / `conflict()` and the long lists when their revision moves.
//!
//! The records (`model`, `command`) mirror the core's types instead of
//! annotating them, so the core stays free of FFI concerns and this crate is
//! the whole API a front end sees.
//!
//! Threading: callbacks arrive on runtime worker threads (or the sender's),
//! never while the core is locked, so a listener may call back into
//! `SquirkenCore` synchronously. They arrive in the order the core produced
//! them: each update's output is queued under the core lock and one thread at
//! a time drains the queue (`Inner::drain`).

pub mod command;
pub mod model;

use std::collections::VecDeque;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, Weak};

use futures::StreamExt;
use squirken_core::controller::{Command, Core, CoreMsg, Event, OpenFile, Prompt, PromptKind, Update};
use squirken_core::git::remote::CredentialRequest;
use squirken_core::syntax;

pub use command::*;
pub use model::*;

/// Implemented by the front-end bridge (`squirken-frb`).
pub trait CoreListener: Send + Sync {
    /// The state changed: pull `snapshot()`, and what its revisions say moved.
    fn on_change(&self, revision: u64, graph_rev: u64, diff_rev: u64);
    fn on_event(&self, event: FfiEvent);
}

/// The local branch a remote branch checks out as (`origin/feature` → `feature`).
pub fn local_name_for_remote(remote: String) -> String {
    squirken_core::git::branch::local_name_for_remote(&remote).to_string()
}

// --- the driver -------------------------------------------------------------

/// What one update leaves for the listener, delivered in order.
struct Output {
    events: Vec<Event>,
    /// `(revision, graph_rev, diff_rev)` right after the update.
    revs: (u64, u64, u64),
    /// The repository to watch after the update (`None`: none, or the
    /// watcher failed and the front end polls).
    watch: Option<PathBuf>,
}

struct Inner {
    core: Mutex<Core>,
    runtime: Mutex<Option<tokio::runtime::Runtime>>,
    handle: tokio::runtime::Handle,
    listener: Arc<dyn CoreListener>,
    /// The watched repository and its watcher task.
    watch: Mutex<Option<(PathBuf, tokio::task::JoinHandle<()>)>>,
    /// The credential question the running transport is paused on, which
    /// decides how an answer is shaped.
    credential: Mutex<Option<CredentialRequest>>,
    /// Updates' outputs not delivered yet, in update order (pushed while the
    /// core is locked, so the order is the core's).
    queue: Mutex<VecDeque<Output>>,
    /// A thread is delivering the queue: the others leave it their outputs.
    draining: AtomicBool,
}

impl Drop for Inner {
    fn drop(&mut self) {
        // May run on a runtime thread (the last `Arc` held by a task): a
        // background shutdown is the only kind allowed there.
        if let Some(rt) = self.runtime.lock().ok().and_then(|mut r| r.take()) {
            rt.shutdown_background();
        }
    }
}

/// Clears `Inner::draining` even if a listener panics, so delivery resumes.
struct Draining<'a>(&'a AtomicBool);

impl Drop for Draining<'_> {
    fn drop(&mut self) {
        self.0.store(false, Ordering::SeqCst);
    }
}

impl Inner {
    fn dispatch(self: &Arc<Self>, msg: impl Into<CoreMsg>) {
        {
            let Ok(mut core) = self.core.lock() else { return };
            let update = core.update(msg);
            self.enqueue(&core, update);
        }
        self.drain();
    }

    /// Spawn the update's effects and queue its output. Called with the core
    /// locked (`core` is the guard's), so outputs queue in update order.
    fn enqueue(self: &Arc<Self>, core: &Core, update: Update) {
        for effect in update.effects {
            let weak = Arc::downgrade(self);
            self.handle.spawn(async move {
                let mut messages = effect.into_stream();
                while let Some(msg) = messages.next().await {
                    let Some(inner) = weak.upgrade() else { return };
                    inner.dispatch(msg);
                }
            });
        }
        for event in &update.events {
            match event {
                Event::Prompt(Prompt::Credentials(request)) => {
                    if let Ok(mut pending) = self.credential.lock() {
                        *pending = Some(request.clone());
                    }
                }
                // The transport ended (or asked again): no answer is expected.
                Event::PromptClosed(PromptKind::Credentials) => {
                    if let Ok(mut pending) = self.credential.lock() {
                        *pending = None;
                    }
                }
                _ => {}
            }
        }
        let output = Output {
            events: update.events,
            revs: (core.revision, core.graph_rev, core.diff_rev),
            watch: core.repo_path.clone().filter(|_| core.watcher_ok),
        };
        if let Ok(mut queue) = self.queue.lock() {
            queue.push_back(output);
        }
    }

    /// Deliver queued outputs, in order, from one thread at a time. Called
    /// with the core unlocked. A listener calling back synchronously (or
    /// another thread finishing an effect meanwhile) only queues: the thread
    /// already draining delivers it next.
    fn drain(self: &Arc<Self>) {
        loop {
            if self.draining.compare_exchange(false, true, Ordering::SeqCst, Ordering::SeqCst).is_err() {
                return;
            }
            {
                let _draining = Draining(&self.draining);
                loop {
                    let next = self.queue.lock().ok().and_then(|mut q| q.pop_front());
                    let Some(output) = next else { break };
                    self.sync_watcher(output.watch);
                    for event in output.events {
                        self.listener.on_event(ffi_event(event));
                    }
                    let (revision, graph_rev, diff_rev) = output.revs;
                    self.listener.on_change(revision, graph_rev, diff_rev);
                }
            }
            // Queued between the last pop and the flag's release: deliver it
            // (unless another thread took over).
            if self.queue.lock().map(|q| q.is_empty()).unwrap_or(true) {
                return;
            }
        }
    }

    /// Keep one filesystem watcher on the open repository (from `drain`
    /// only, so targets apply in update order).
    fn sync_watcher(self: &Arc<Self>, path: Option<PathBuf>) {
        let Ok(mut watch) = self.watch.lock() else { return };
        if watch.as_ref().map(|(p, _)| p) == path.as_ref() {
            return;
        }
        if let Some((_, task)) = watch.take() {
            task.abort();
        }
        if let Some(path) = path {
            let weak: Weak<Inner> = Arc::downgrade(self);
            let events = squirken_core::watcher::watch(&path);
            let task = self.handle.spawn(async move {
                // Not `pin!`: it expands to `super let`, which flutter_rust_bridge
                // (reading this crate for `squirken-frb`) can't parse.
                let mut events = Box::pin(events);
                while let Some(event) = events.next().await {
                    let Some(inner) = weak.upgrade() else { return };
                    inner.dispatch(Command::RepoWatch(event));
                }
            });
            *watch = Some((path, task));
        }
    }

    fn read<T>(&self, f: impl FnOnce(&Core) -> T) -> T {
        let core = self.core.lock().unwrap_or_else(|e| e.into_inner());
        f(&core)
    }
}

/// The Squirken core, as seen from a front end.
pub struct SquirkenCore {
    inner: Arc<Inner>,
}

impl SquirkenCore {
    /// Start on a core built by `boot` (`Core::new`, or `Core::with_settings`
    /// in tests so the user's settings file is never touched).
    pub fn start(listener: Arc<dyn CoreListener>, boot: impl FnOnce() -> (Core, Update)) -> Arc<Self> {
        squirken_core::git::repo::init_limits();
        // Git work runs on the blocking pool (or its own transfer threads), so
        // two async workers are plenty; a bounded pool keeps a fan-out (one
        // summary per workspace repo) from spawning a thread per repo.
        let runtime = tokio::runtime::Builder::new_multi_thread()
            .enable_all()
            .worker_threads(2)
            .max_blocking_threads(8)
            .thread_keep_alive(std::time::Duration::from_secs(10))
            .thread_name("squirken-core")
            .build()
            .expect("tokio runtime");
        let handle = runtime.handle().clone();
        let (core, update) = {
            let _guard = handle.enter();
            boot()
        };
        let inner = Arc::new(Inner {
            core: Mutex::new(core),
            runtime: Mutex::new(Some(runtime)),
            handle,
            listener,
            watch: Mutex::new(None),
            credential: Mutex::new(None),
            queue: Mutex::new(VecDeque::new()),
            draining: AtomicBool::new(false),
        });
        {
            let core = inner.core.lock().unwrap_or_else(|e| e.into_inner());
            inner.enqueue(&core, update);
        }
        inner.drain();
        Arc::new(SquirkenCore { inner })
    }
}

impl SquirkenCore {
    /// Load the shared settings (the platform config file) and reopen the
    /// active workspace's last repository.
    pub fn new(listener: Arc<dyn CoreListener>) -> Arc<Self> {
        Self::start(listener, Core::new)
    }

    /// Send a command. Returns at once: its effects run in the background and
    /// report through the listener.
    pub fn send(&self, command: FfiCommand) {
        let credential = match &command {
            FfiCommand::AnswerCredentials { .. } => self.inner.credential.lock().ok().and_then(|mut c| c.take()),
            _ => None,
        };
        self.inner.dispatch(command.into_command(credential.as_ref()));
    }

    /// Everything cheap (pulled on every change); the long lists come from their own getters.
    pub fn snapshot(&self) -> FfiSnapshot {
        self.inner.read(|c| model::snapshot(c))
    }

    /// The branches, tags, stashes and worktrees — pulled when `snapshot().refs_rev` moves.
    pub fn refs(&self) -> FfiRefs {
        self.inner.read(|c| model::refs(c))
    }

    /// The working tree's status — pulled when `snapshot().status_rev` moves.
    pub fn status(&self) -> FfiStatus {
        self.inner.read(|c| model::status(c))
    }

    /// The selected commit's details — pulled when `snapshot().details_rev` moves.
    pub fn commit_details(&self) -> Option<FfiCommitDetails> {
        self.inner.read(|c| model::commit_details(c))
    }

    /// The conflicted file on screen — pulled when `snapshot().diff_rev` moves.
    pub fn conflict(&self) -> Option<FfiConflictFile> {
        self.inner.read(|c| c.conflict.as_ref().map(model::conflict))
    }

    /// The graph for a front end holding revision `known_rev`: only the rows
    /// that changed since when `known_rev` is the previous revision (loading
    /// one more page sends that page, not the whole log again), else all of
    /// them. See `FfiGraphPage`.
    pub fn graph_since(&self, known_rev: u64) -> FfiGraphPage {
        let (graph, rev, start) = self.inner.read(|c| (c.graph.clone(), c.graph_rev, c.graph_changed_from(known_rev)));
        model::graph_page(&graph, rev, start)
    }

    /// The workspace's changes in progress since `changes_rev` `known_rev` (see `FfiChangesUpdate`) — pulled when it moves.
    pub fn workspace_changes_since(&self, known_rev: u64) -> FfiChangesUpdate {
        // Shared handles under the lock; the (diff-heavy) records outside it.
        let (rev, full, rows) = self.inner.read(|c| model::workspace_changes_rows(c, known_rev));
        FfiChangesUpdate { rev, full, repos: model::workspace_changes(rows) }
    }

    /// The file browser's file paths, sorted (empty unless shown) — pulled when `snapshot().files_rev` moves.
    pub fn files_list(&self) -> Vec<String> {
        let paths = self.inner.read(|c| c.files.as_ref().map(|f| f.paths.clone()));
        paths.map(|p| p.to_vec()).unwrap_or_default()
    }

    /// The file open in the file browser — pulled when `snapshot().file_rev` moves.
    pub fn open_file(&self) -> Option<FfiFileView> {
        self.browsed_file().map(|f| model::file_view(&f))
    }

    /// A page of the open file's lines (see `FfiFileContent::Text`).
    pub fn file_lines(&self, start: u32, count: u32) -> Vec<FfiFileLine> {
        let file = self.browsed_file();
        file.map(|f| model::file_lines(&f, start as usize, count as usize)).unwrap_or_default()
    }

    /// The open pull requests, or the merged and closed ones (empty until listed) — pulled when `snapshot().pulls_rev` moves.
    pub fn pull_requests(&self, closed: bool) -> Vec<FfiPullRequest> {
        let list = self.inner.read(|c| {
            let pulls = c.pulls.as_ref()?;
            if closed { pulls.closed.clone() } else { Some(pulls.open.clone()) }
        });
        list.map(|l| l.iter().map(model::pull_request).collect()).unwrap_or_default()
    }

    /// The detail of the pull request shown, once loaded — pulled when `snapshot().pull_rev` moves.
    pub fn pull_detail(&self) -> Option<FfiPullDetail> {
        let detail = self.inner.read(|c| c.pulls.as_ref().and_then(|p| p.detail.clone()));
        detail.map(|d| model::pull_detail(&d))
    }

    /// The active workflows (empty until listed) — pulled when `snapshot().actions_rev` moves.
    pub fn workflows(&self) -> Vec<FfiWorkflow> {
        let list = self.inner.read(|c| c.actions.as_ref().map(|a| a.workflows.clone()));
        list.map(|l| l.iter().map(model::workflow).collect()).unwrap_or_default()
    }

    /// The latest runs (empty until listed) — pulled when `snapshot().actions_rev` moves.
    pub fn workflow_runs(&self) -> Vec<FfiWorkflowRun> {
        let list = self.inner.read(|c| c.actions.as_ref().map(|a| a.runs.clone()));
        list.map(|l| l.iter().map(model::workflow_run).collect()).unwrap_or_default()
    }

    /// The jobs of the run shown, once loaded — pulled when `snapshot().run_rev` moves.
    pub fn run_detail(&self) -> Option<FfiRunDetail> {
        let detail = self.inner.read(|c| c.actions.as_ref().and_then(|a| a.detail.clone()));
        detail.map(|d| model::run_detail(&d))
    }

    fn browsed_file(&self) -> Option<Arc<OpenFile>> {
        self.inner.read(|c| c.files.as_ref().and_then(|f| f.open.clone()))
    }

    /// The file being edited, as read: the editor's starting text. Not part
    /// of `snapshot()` (pulled on every change) since it never changes during
    /// an edit session.
    pub fn edit_text(&self) -> Option<String> {
        self.inner.read(|c| c.edit.as_ref().map(|e| e.file.on_disk.clone()))
    }

    /// The syntax spans of `text`, the edited file's buffer, as UTF-16 offsets into it.
    pub fn edit_spans(&self, text: &str) -> Vec<FfiSpan> {
        let path = self.inner.read(|c| c.edit.as_ref().map(|e| e.file.path.clone()));
        path.map(|p| model::ffi_spans(&syntax::utf16_spans(&p, text))).unwrap_or_default()
    }

    /// The diff on screen, if one is loaded (a conflict shows in `conflict()`).
    pub fn diff(&self, layout: FfiDiffLayout) -> Option<FfiDiff> {
        // Shared handles under the lock; the records outside it.
        let parts = self.inner.read(|c| model::diff_parts(c));
        parts.map(|p| model::diff(p, layout))
    }

    /// Graph lane colors as 0xRRGGBB, indexed by `FfiParentLink::color % len`.
    pub fn lane_colors(&self) -> Vec<u32> {
        squirken_core::design::LANES
            .iter()
            .map(|[r, g, b]| (*r as u32) << 16 | (*g as u32) << 8 | *b as u32)
            .collect()
    }

    /// `[row height, lane width]` of the graph layout, in points.
    pub fn graph_metrics(&self) -> Vec<f32> {
        vec![squirken_core::design::GRAPH_ROW_H, squirken_core::design::GRAPH_LANE_W]
    }
}

#[cfg(test)]
mod tests {
    use std::sync::mpsc;
    use std::time::Duration;

    use squirken_core::git::testutil::TestRepo;
    use squirken_core::settings::{Settings, Workspace};

    use super::*;

    struct Probe(Mutex<mpsc::Sender<Option<FfiEvent>>>);

    impl CoreListener for Probe {
        fn on_change(&self, _revision: u64, _graph_rev: u64, _diff_rev: u64) {
            let _ = self.0.lock().unwrap().send(None);
        }
        fn on_event(&self, event: FfiEvent) {
            let _ = self.0.lock().unwrap().send(Some(event));
        }
    }

    fn core_with(workspace: Workspace) -> (Arc<SquirkenCore>, mpsc::Receiver<Option<FfiEvent>>) {
        let (tx, rx) = mpsc::channel();
        let mut settings = Settings::default();
        settings.workspaces.push(workspace);
        settings.ensure_workspace();
        let core = SquirkenCore::start(Arc::new(Probe(Mutex::new(tx))), || Core::with_settings(settings));
        (core, rx)
    }

    fn graph_rev(core: &SquirkenCore) -> u64 {
        core.snapshot().graph_rev
    }

    /// Wait (bounded) until `done` holds, draining listener callbacks.
    fn wait_for(rx: &mpsc::Receiver<Option<FfiEvent>>, mut done: impl FnMut() -> bool) {
        for _ in 0..200 {
            if done() {
                return;
            }
            let _ = rx.recv_timeout(Duration::from_millis(25));
        }
        panic!("timed out");
    }

    #[test]
    fn drives_a_repo_end_to_end() {
        let t = TestRepo::new();
        t.commit_file("a", "1\n", "c1");
        t.commit_file("a", "1\n2\n", "c2");
        t.branch("feature");
        let (core, rx) = core_with(Workspace::new("W"));

        core.send(FfiCommand::OpenRepo { path: t.workdir().display().to_string() });
        wait_for(&rx, || core.graph_since(0).nodes.len() == 2);
        let graph = core.graph_since(0);
        assert_eq!(graph.nodes[0].summary, "c2");
        assert_eq!(graph.nodes[0].parents[0].row, Some(graph.nodes[1].row));
        // c1 is the root: no parent link at all.
        assert!(graph.nodes[1].parents.is_empty());
        // One author, shared by both nodes.
        assert_eq!(graph.authors.len(), 1);
        assert_eq!((graph.nodes[0].author, graph.nodes[1].author), (0, 0));
        assert!(core.refs().branches.iter().any(|b| b.name == "feature" && b.full_ref == "refs/heads/feature"));
        assert_eq!(core.snapshot().overview.len(), 1);
        // A label on the older commit: a front end at the previous revision
        // gets that row only (the newer one, its parent unmoved, is kept);
        // one with an unknown revision gets them all.
        let rev = graph_rev(&core);
        let c1 = t.repo.revparse_single("HEAD~1").unwrap().peel_to_commit().unwrap();
        t.repo.branch("side", &c1, false).unwrap();
        core.send(FfiCommand::Refresh);
        wait_for(&rx, || graph_rev(&core) > rev);
        let page = core.graph_since(rev);
        assert_eq!((page.start, page.nodes.len()), (1, 1));
        assert_eq!(page.authors.len(), 1);
        let all = core.graph_since(0);
        assert_eq!((all.start, all.nodes.len()), (0, 2));

        // Selecting a commit loads its details and its first file's diff.
        let c2 = graph.nodes[0].oid.clone();
        core.send(FfiCommand::SelectCommit { oid: c2.clone() });
        wait_for(&rx, || core.diff(FfiDiffLayout::SideBySide).is_some());
        let diff = core.diff(FfiDiffLayout::SideBySide).unwrap();
        assert_eq!(diff.path, "a");
        assert_eq!(diff.additions, 1);
        assert!(matches!(diff.rows.first(), Some(FfiSideRow::Header { hunk: 0, .. })));
        assert!(diff.hunks.is_empty() && !diff.empty);
        // Only the asked-for layout is built.
        let unified = core.diff(FfiDiffLayout::Unified).unwrap();
        assert!(unified.rows.is_empty());
        assert_eq!(unified.hunks.len(), 1);
        assert_eq!(core.commit_details().unwrap().oid, c2);

        // Writes go through the same controller.
        std::fs::write(t.path().join("c"), "3").unwrap();
        core.send(FfiCommand::Refresh);
        wait_for(&rx, || core.status().unstaged.len() == 1);
        core.send(FfiCommand::StageAll);
        wait_for(&rx, || core.status().staged.len() == 1);
        core.send(FfiCommand::Commit { message: "c3".into() });
        wait_for(&rx, || core.graph_since(0).nodes.first().is_some_and(|n| n.summary == "c3"));
        assert_eq!(local_name_for_remote("origin/x/y".into()), "x/y");
    }

    #[test]
    fn the_edited_buffer_is_highlighted() {
        let t = TestRepo::new();
        t.commit_file("a.rs", "fn a() {}\n", "c1");
        std::fs::write(t.path().join("a.rs"), "fn b() {}\n").unwrap();
        let (core, rx) = core_with(Workspace::new("W"));
        assert!(core.edit_spans("fn c() {}\n").is_empty());

        core.send(FfiCommand::OpenRepo { path: t.workdir().display().to_string() });
        wait_for(&rx, || core.status().unstaged.len() == 1);
        core.send(FfiCommand::ShowDiff { request: FfiDiffRequest::Unstaged { path: "a.rs".into() } });
        wait_for(&rx, || core.diff(FfiDiffLayout::Unified).is_some());
        core.send(FfiCommand::StartEdit);
        wait_for(&rx, || core.edit_text().is_some());
        let spans = core.edit_spans("// hi\nfn c() {}\n");
        assert_eq!((spans[0].start, spans[0].token), (0, FfiToken::Comment));
        assert!(spans.iter().any(|s| (s.start, s.end, s.token) == (6, 8, FfiToken::Keyword)));
    }

    #[test]
    fn errors_arrive_as_notices() {
        let (core, rx) = core_with(Workspace::new("W"));
        core.send(FfiCommand::OpenRepo { path: "/definitely/not/a/repo".into() });
        let mut got = None;
        for _ in 0..200 {
            if let Ok(Some(FfiEvent::Notify { kind: FfiNoticeKind::Error, text })) =
                rx.recv_timeout(Duration::from_millis(25))
            {
                got = Some(text);
                break;
            }
        }
        assert!(got.unwrap().starts_with("Couldn't open repository"));
    }

    /// Calls back into the core from inside the listener, as Dart's bridge may.
    struct Reentrant {
        core: Mutex<Option<Weak<SquirkenCore>>>,
        seen: Mutex<Vec<u64>>,
    }

    impl CoreListener for Reentrant {
        fn on_change(&self, revision: u64, _graph_rev: u64, _diff_rev: u64) {
            self.seen.lock().unwrap().push(revision);
            let core = self.core.lock().unwrap().as_ref().and_then(Weak::upgrade);
            if let Some(core) = core {
                // Reading and sending from the callback never deadlocks.
                let _ = core.snapshot();
                if revision == 5 {
                    core.send(FfiCommand::RefreshSummaries);
                }
            }
        }
        fn on_event(&self, _event: FfiEvent) {}
    }

    #[test]
    fn changes_arrive_in_order_even_with_reentrant_listeners() {
        let t = TestRepo::new();
        t.commit_file("a", "1", "c1");
        let listener = Arc::new(Reentrant { core: Mutex::new(None), seen: Mutex::new(Vec::new()) });
        let mut settings = Settings::default();
        let mut ws = Workspace::new("W");
        ws.add(squirken_core::git::canonical(t.path()));
        settings.workspaces.push(ws);
        settings.ensure_workspace();
        let core = SquirkenCore::start(listener.clone(), || Core::with_settings(settings));
        *listener.core.lock().unwrap() = Some(Arc::downgrade(&core));
        for _ in 0..20 {
            core.send(FfiCommand::RefreshSummaries);
        }
        let mut last = 0;
        for _ in 0..200 {
            std::thread::sleep(Duration::from_millis(10));
            let n = listener.seen.lock().unwrap().len();
            if n == last && n > 20 {
                break;
            }
            last = n;
        }
        let seen = listener.seen.lock().unwrap().clone();
        assert!(seen.len() > 20);
        assert!(seen.windows(2).all(|w| w[0] < w[1]), "out of order: {seen:?}");
    }

    #[test]
    fn file_lines_come_by_pages_with_their_own_spans() {
        use squirken_core::git::tree::FileContent;
        use squirken_core::syntax::Token;
        let file = OpenFile {
            path: "a.rs".into(),
            content: FileContent::Text("a\nb\nc\n".into()),
            spans: Some(vec![vec![], vec![(0, 1, Token::Keyword)], vec![]]),
        };
        let page = model::file_lines(&file, 1, 5);
        assert_eq!(page.iter().map(|l| l.text.as_str()).collect::<Vec<_>>(), ["b", "c"]);
        assert_eq!(page[0].spans.len(), 1);
        assert!(page[1].spans.is_empty());
    }

    #[test]
    fn pull_request_commands_and_records_mirror_the_core() {
        let merge = FfiCommand::MergePull { number: 7, method: FfiMergeMethod::Squash, delete_branch: true };
        assert!(matches!(
            merge.into_command(None),
            Command::MergePull { number: 7, method: squirken_core::pulls::MergeMethod::Squash, delete_branch: true }
        ));
        let review = FfiCommand::ReviewPull { number: 3, verdict: FfiReviewVerdict::RequestChanges, body: "Why?".into() };
        assert!(matches!(
            review.into_command(None),
            Command::ReviewPull { number: 3, verdict: squirken_core::pulls::ReviewVerdict::RequestChanges, .. }
        ));
        assert!(matches!(FfiCommand::SelectPull { number: None }.into_command(None), Command::SelectPull(None)));

        let pull = squirken_core::pulls::PullRequest {
            number: 12,
            title: "Add login".into(),
            author: "dana".into(),
            state: squirken_core::pulls::PullState::Draft,
            source: "feat/login".into(),
            target: "main".into(),
            url: "https://example.com/pull/12".into(),
            updated: 60,
        };
        let record = model::pull_request(&pull);
        assert_eq!((record.number, record.state, record.updated), (12, FfiPullState::Draft, 60));
        assert_eq!(record.source, "feat/login");
    }

    #[test]
    fn actions_commands_and_records_mirror_the_core() {
        let input = FfiInputValue { name: "env".into(), value: "staging".into() };
        let dispatch = FfiCommand::DispatchWorkflow { workflow: "deploy.yml".into(), reference: "main".into(), inputs: vec![input] };
        let Command::DispatchWorkflow { workflow, reference, inputs } = dispatch.into_command(None) else { panic!("not a dispatch") };
        assert_eq!((workflow.as_str(), reference.as_str()), ("deploy.yml", "main"));
        assert_eq!(inputs, [("env".to_string(), "staging".to_string())]);
        // Run ids pass 32 bits on GitHub.
        let rerun = FfiCommand::RerunRun { id: 12_345_678_901, failed_only: true };
        assert!(matches!(rerun.into_command(None), Command::RerunRun { id: 12_345_678_901, failed_only: true }));

        let workflow = squirken_core::actions::Workflow {
            id: "161335".into(),
            name: "Deploy".into(),
            key: "deploy.yml".into(),
            dispatchable: true,
            inputs: vec![squirken_core::actions::WorkflowInput {
                name: "env".into(),
                description: String::new(),
                kind: squirken_core::actions::InputKind::Choice(vec!["staging".into()]),
                default: "staging".into(),
                required: true,
            }],
        };
        let record = model::workflow(&workflow);
        assert_eq!(record.inputs[0].kind, FfiInputKind::Choice { options: vec!["staging".into()] });
        assert!(record.dispatchable);
    }
}
