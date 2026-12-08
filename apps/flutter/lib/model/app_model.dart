/// The Flutter shell around the Rust core — the counterpart of the macOS
/// app's `AppModel`. The core owns the domain state (pulled as `snap`,
/// `graph`, `diff` when it reports a change); this class owns only what is
/// about the screen: the current view, sheets and confirmations, form
/// buffers, the commit message and editor text, toasts and the palette.
library;

import 'dart:async';
import 'dart:io' show exit;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../bridge.dart';
import '../core_text.dart';
import '../l10n/l10n.dart';
import '../ui/graph/graph_layout.dart';
import 'diff_rows.dart';
import 'file_tree.dart';
import 'prefs.dart';
import 'ui_types.dart';

export 'ui_types.dart';

class AppModel extends ChangeNotifier {
  AppModel(this.core, this.prefs)
      : snap = core.snapshot(),
        laneColors = core.laneColors().map((rgb) => Color(0xFF000000 | rgb)).toList(),
        rowHeight = core.graphMetrics()[0],
        laneWidth = core.graphMetrics()[1] {
    _refsRev = snap.refsRev;
    _statusRev = snap.statusRev;
    _detailsRev = snap.detailsRev;
    _setIdentityForm(snap.defaultIdentity);
    // The core suggests the first screen; decide from the state too (boot
    // events may have been buffered before we listened).
    view = snap.repo == null ? FfiView.overview : FfiView.history;
    _signals = core.signals().listen(_onSignal);
    prefs.addListener(_prefsChanged);
    _pull(full: true);
    _startTimers();
    if (kReleaseMode) core.send(command: const FfiCommand.checkForUpdates(interactive: false));
  }

  final CoreHandle core;
  final UiPrefs prefs;

  // MARK: Core state (pulled)

  FfiSnapshot snap;
  FfiGraph graph = const FfiGraph(nodes: [], authors: [], laneCount: 0, hasMore: false);

  /// The graph's lanes and dots, bucketed per tile: rebuilt with `graph`.
  GraphLayout graphLayout = GraphLayout.empty();

  /// Bumped whenever `graph` is replaced (cheap identity for painters).
  int graphVersion = 0;

  /// The diff on screen, in `diffLayout` only (the core builds just that one).
  FfiDiff? diff;
  List<UnifiedRow> unifiedRows = const [];
  DecodedImages diffImages = DecodedImages();

  final List<Color> laneColors;
  final double rowHeight;
  final double laneWidth;

  // MARK: UI state

  /// `overview` shows the workspace dashboard; `history` and `changes` both
  /// show the repo screen (`changes` = the WIP row is selected), `files` its file browser.
  FfiView view = FfiView.overview;

  /// The center column shows the diff instead of the graph. Set by a file
  /// click (or a conflict opening), cleared by Back / Esc / a new selection.
  bool diffFocus = false;
  bool inspectorShown = true;
  SettingsTab settingsTab = SettingsTab.general;
  Sheet? sheet;
  Confirm? confirm;
  final List<Toast> toasts = [];
  bool paletteOpen = false;
  /// The palette lists only repositories, of every workspace (⌘P).
  bool paletteRepositories = false;
  OverviewFilter overviewFilter = OverviewFilter.all;

  /// The overview's table, or the workspace's changes side by side.
  OverviewMode _overviewMode = OverviewMode.repositories;
  OverviewMode get overviewMode => _overviewMode;
  set overviewMode(OverviewMode m) {
    if (m == _overviewMode) return;
    _overviewMode = m;
    _syncChangesShown();
    notifyListeners();
  }

  /// Every workspace repository's changes in progress, while the overview
  /// shows them (pulled when `changesRev` moves).
  List<FfiRepoChanges> workspaceChanges = const [];

  /// Files of the side-by-side changes whose patch is unfolded (`changedFileKey`).
  final Set<String> expandedChanges = {};

  static String changedFileKey(String repo, FfiChangedFile f) => '$repo\n${f.staged ? 's' : 'u'}\n${f.path}';

  void toggleChangedFile(String repo, FfiChangedFile f) {
    final key = changedFileKey(repo, f);
    if (!expandedChanges.remove(key)) expandedChanges.add(key);
    notifyListeners();
  }

  /// Unfold (true) or fold every file of `repo`.
  void expandAllChanges(FfiRepoChanges repo, bool expand) {
    for (final f in repo.files) {
      final key = changedFileKey(repo.path, f);
      expand ? expandedChanges.add(key) : expandedChanges.remove(key);
    }
    notifyListeners();
  }

  /// Whether the core is reading the workspace's changes (asked once per switch).
  bool _changesShown = false;
  BigInt? _changesRev;
  int _changesLoad = 0;

  /// Tell the core whether the side-by-side changes are on screen. Returns
  /// true when it just started showing them (which refreshes everything).
  bool _syncChangesShown() {
    final want = view == FfiView.overview && _overviewMode == OverviewMode.changes;
    if (want == _changesShown) return false;
    _changesShown = want;
    core.send(command: FfiCommand.showWorkspaceChanges(shown: want));
    if (!want) workspaceChanges = const [];
    return want;
  }

  Future<void> _loadChanges() async {
    final load = ++_changesLoad;
    if (!_changesShown) {
      workspaceChanges = const [];
      return;
    }
    final changes = await core.workspaceChanges();
    if (_disposed || load != _changesLoad) return;
    workspaceChanges = changes;
    notifyListeners();
  }

  /// Open `repo` on its changes with `request`'s diff in the center column.
  void openChangedFile(String repo, FfiChangedFile f) {
    final request = f.staged ? FfiDiffRequest.staged(path: f.path) : FfiDiffRequest.unstaged(path: f.path);
    _openThenDo(repo, () => send(const FfiCommand.selectWorkingTree(), andThen: () => openFile(request)));
  }

  // MARK: File browser

  /// The file browser's files as a folder tree (pulled when `filesRev` moves).
  List<TreeNode<String>> browserTree = const [];

  /// The file open in the file browser (pulled when `fileRev` moves); its lines come by pages (`browsedLine`).
  FfiFileView? browsedFile;

  static const _filePageSize = 500;
  final Map<int, List<FfiFileLine>> _filePages = {};
  final Set<int> _filePagesLoading = {};

  /// Bumped when a page of the open file's lines lands.
  int filePagesRev = 0;

  BigInt? _filesRev;
  BigInt? _fileRev;
  int _filesLoad = 0;
  int _fileLoad = 0;

  /// Whether the core was asked to show the file browser (asked once per switch).
  bool _filesShown = false;

  /// Browse the files of `source`: the core switches to the file browser once asked.
  void browseFiles(FfiTreeSource source) {
    _filesShown = true;
    send(FfiCommand.browseFiles(source: source));
  }

  void openBrowsedFile(String path) => send(FfiCommand.openFile(path: path));

  /// The view takes the graph's place, and its inspector's (files, pull requests, actions).
  bool get graphHidden => view == FfiView.files || view == FfiView.pullRequests || view == FfiView.actions;

  /// From the overview, the file browser, the pull requests or the actions to the graph's `v`.
  void _toGraph(FfiView v) {
    if (view == FfiView.overview || graphHidden) view = v;
    _syncFilesShown();
  }

  /// Left the file browser: the core stops following it.
  void _syncFilesShown() {
    if (view == FfiView.files || !_filesShown) return;
    _filesShown = false;
    core.send(command: const FfiCommand.browseFiles());
  }

  Future<void> _loadFiles() async {
    final load = ++_filesLoad;
    final paths = await core.filesList();
    if (_disposed || load != _filesLoad) return;
    browserTree = buildFileTree(paths, (p) => p);
    notifyListeners();
  }

  Future<void> _loadOpenFile() async {
    final load = ++_fileLoad;
    final file = await core.openFile();
    // The first page comes with the file: no blank lines flash.
    final first = file?.content is FfiFileContent_Text ? await core.fileLines(start: 0, count: _filePageSize) : null;
    if (_disposed || load != _fileLoad) return;
    _filePages
      ..clear()
      ..addAll({0: ?first});
    _filePagesLoading.clear();
    browsedFile = file;
    filePagesRev++;
    notifyListeners();
  }

  /// Line `i` of the open file, or null while its page loads.
  FfiFileLine? browsedLine(int i) {
    final lines = _filePages[i ~/ _filePageSize];
    if (lines == null) {
      _loadFilePage(i ~/ _filePageSize);
      return null;
    }
    final at = i % _filePageSize;
    return at < lines.length ? lines[at] : null;
  }

  Future<void> _loadFilePage(int page) async {
    if (!_filePagesLoading.add(page)) return;
    final load = _fileLoad;
    final lines = await core.fileLines(start: page * _filePageSize, count: _filePageSize);
    if (_disposed || load != _fileLoad) return;
    _filePagesLoading.remove(page);
    _filePages[page] = lines;
    filePagesRev++;
    notifyListeners();
  }

  // MARK: Pull requests

  /// The open pull requests, and the merged and closed ones once listed (pulled when `pullsRev` moves).
  List<FfiPullRequest> openPulls = const [];
  List<FfiPullRequest> closedPulls = const [];

  /// The detail of the pull request shown (pulled when `pullRev` moves).
  FfiPullDetail? pullDetail;

  /// The pull requests view lists the merged and closed ones rather than the open ones.
  bool pullsClosed = false;

  BigInt? _pullsRev;
  BigInt? _pullRev;
  int _pullsLoad = 0;
  int _pullLoad = 0;

  List<FfiPullRequest> get shownPulls => pullsClosed ? closedPulls : openPulls;

  /// List the open pull requests, or the merged and closed ones (read once asked).
  void showClosedPulls(bool closed) {
    pullsClosed = closed;
    if (closed && snap.pulls?.closedLoaded != true) send(const FfiCommand.refreshPulls(closed: true));
    notifyListeners();
  }

  void selectPull(int? number) => send(FfiCommand.selectPull(number: number));

  /// Reload the repository, and the pull requests while they are shown.
  void refresh() {
    send(const FfiCommand.refresh());
    if (view == FfiView.pullRequests) _refreshPulls();
    if (view == FfiView.actions) _refreshActions();
  }

  void _refreshPulls() {
    if (snap.pulls != null) send(FfiCommand.refreshPulls(closed: pullsClosed));
  }

  // MARK: Actions

  /// The active workflows and the latest runs (pulled when `actionsRev` moves).
  List<FfiWorkflow> workflows = const [];
  List<FfiWorkflowRun> runs = const [];

  /// The jobs of the run shown (pulled when `runRev` moves).
  FfiRunDetail? runDetail;

  /// The runs listed are this workflow's (`FfiWorkflow.key`); `null`: every workflow's.
  String? runsWorkflow;

  BigInt? _actionsRev;
  BigInt? _runRev;
  int _actionsLoad = 0;
  int _runLoad = 0;

  /// When a workflow was last started: its run shows up on the forge a few seconds later.
  DateTime? _dispatchedAt;

  List<FfiWorkflowRun> get shownRuns =>
      runsWorkflow == null ? runs : runs.where((r) => r.key == runsWorkflow).toList();

  void showRunsOf(String? workflow) {
    runsWorkflow = workflow;
    notifyListeners();
  }

  void selectRun(int? id) => send(FfiCommand.selectRun(id: id));

  void dispatchWorkflow(String workflow, String reference, List<FfiInputValue> inputs) {
    _dispatchedAt = DateTime.now();
    send(FfiCommand.dispatchWorkflow(workflow: workflow, reference: reference, inputs: inputs));
  }

  /// Re-list the runs, and the workflows when `workflows`.
  void _refreshActions({bool workflows = true}) {
    if (snap.actions != null) send(FfiCommand.refreshActions(workflows: workflows));
  }

  /// Whether the runs shown may still change: one is running, or one was just started.
  bool get _runsMoving {
    final started = _dispatchedAt;
    if (started != null && DateTime.now().difference(started) < const Duration(minutes: 1)) return true;
    return runs.any((r) => r.state == FfiCheckState.pending) || runDetail?.run.state == FfiCheckState.pending;
  }

  Future<void> _loadActions() async {
    final load = ++_actionsLoad;
    final list = await core.workflows();
    final latest = await core.workflowRuns();
    if (_disposed || load != _actionsLoad) return;
    workflows = list;
    runs = latest;
    if (runsWorkflow != null && !list.any((w) => w.key == runsWorkflow)) runsWorkflow = null;
    notifyListeners();
  }

  Future<void> _loadRunDetail() async {
    final load = ++_runLoad;
    final detail = await core.runDetail();
    if (_disposed || load != _runLoad) return;
    runDetail = detail;
    notifyListeners();
  }

  /// The summary of a loaded commit, if the graph has it.
  String? commitSummary(String oid) {
    for (final n in graph.nodes) {
      if (n.oid == oid) return n.summary;
    }
    return null;
  }

  Future<void> _loadPulls() async {
    final load = ++_pullsLoad;
    final open = await core.pullRequests(closed: false);
    final closed = snap.pulls?.closedLoaded == true ? await core.pullRequests(closed: true) : const <FfiPullRequest>[];
    if (_disposed || load != _pullsLoad) return;
    openPulls = open;
    closedPulls = closed;
    notifyListeners();
  }

  Future<void> _loadPullDetail() async {
    final load = ++_pullLoad;
    final detail = await core.pullDetail();
    if (_disposed || load != _pullLoad) return;
    pullDetail = detail;
    notifyListeners();
  }

  /// Another repository: the file browser's unfolded folders were its own.
  void _forgetBrowsedFolders() {
    if (collapsedFileFolders.any((k) => k.startsWith('$filesListKey:'))) {
      collapsedFileFolders.removeWhere((k) => k.startsWith('$filesListKey:'));
      _foldersRev++;
    }
  }

  final commitMessage = TextEditingController();

  /// The editor buffer while `snap.edit` is set.
  final editorText = TextEditingController();

  /// The diff layout (a pref, read from there): changing it — here or in
  /// the prefs — re-reads the diff in that layout (`_prefsChanged`).
  DiffLayout get diffLayout => prefs.diffLayout;
  set diffLayout(DiffLayout v) => prefs.diffLayout = v;

  /// The layout the last diff read asked for.
  DiffLayout? _diffLayoutRead;

  /// For an SVG: its text diff instead of the rendered preview.
  bool diffShowSource = false;
  bool tagsExpanded = false;

  /// Branch-tree folders in their non-default state (local: collapsed, remote: expanded).
  final Set<String> toggledFolders = {};

  /// Toggled folders as `<list>:<path>`: folded in the inspector (`staged:`, `unstaged:`, `commit:`), unfolded in `files:`.
  final Set<String> collapsedFileFolders = {};

  void toggleFileFolder(String key) {
    if (!collapsedFileFolders.remove(key)) collapsedFileFolders.add(key);
    _foldersRev++;
    notifyListeners();
  }

  /// The changes' sections the user folded (`stagedListKey` /
  /// `unstagedListKey`): their rows are hidden, from the keys too.
  final Set<String> foldedChangeSections = {};

  void toggleChangeSection(String listKey) {
    if (!foldedChangeSections.remove(listKey)) foldedChangeSections.add(listKey);
    _foldersRev++;
    notifyListeners();
  }

  /// Bumped when `collapsedFileFolders` or `foldedChangeSections` change
  /// (caches key on it).
  int _foldersRev = 0;
  int get foldersRev => _foldersRev;

  /// A graph row to bring into view (sidebar ref clicks); the graph consumes it.
  String? scrollTarget;

  /// The graph should go back to its top (another repository opened); the
  /// graph consumes it.
  bool scrollToTop = false;

  // Forms that outlive their sheet.
  final identityName = TextEditingController();
  final identityEmail = TextEditingController();
  FfiForgeKind forgeKind = FfiForgeKind.github;
  final forgeUrl = TextEditingController();
  final forgeToken = TextEditingController();
  String? cloneAccount;
  final forgeSearch = TextEditingController();

  /// The account the Clone sheet browses: the picked one, else the first.
  FfiForge? get cloneForge {
    for (final f in snap.forges) {
      if (f.id == cloneAccount) return f;
    }
    return snap.forges.isEmpty ? null : snap.forges.first;
  }

  StreamSubscription<CoreSignal>? _signals;
  final List<Timer> _timers = [];
  BigInt? _graphRev;
  BigInt? _diffRev;
  int _graphLoad = 0;
  int _diffLoad = 0;
  String? _editPath;
  String? _diffPath;
  String? _conflictPath;
  String? _repoPath;
  int _nextToast = 0;

  /// The coalesced pull waiting for its slot (one per ~frame at most).
  Timer? _pullTimer;

  /// The 4s expiry of each transient toast, by id.
  final Map<int, Timer> _toastTimers = {};

  /// Set once disposed: late async results and timers do nothing then.
  bool _disposed = false;

  /// The core revision the last pull processed (a pull of the same revision
  /// has nothing new to apply).
  BigInt? _pulledRev;

  /// What a "discard unsaved edits?" confirmation holds back: the command
  /// and what its caller does once it is sent.
  (FfiCommand, VoidCallback?)? _pendingAfterDiscard;

  /// The last branch click, for double-click-to-checkout.
  (String, DateTime)? _lastBranchClick;

  @override
  void dispose() {
    _disposed = true;
    _signals?.cancel();
    for (final t in _timers) {
      t.cancel();
    }
    _pullTimer?.cancel();
    for (final t in _toastTimers.values) {
      t.cancel();
    }
    _toastTimers.clear();
    prefs.removeListener(_prefsChanged);
    commitMessage.dispose();
    keyFocus.dispose();
    composerFocus.dispose();
    findQuery.dispose();
    findFocus.dispose();
    editorText.dispose();
    identityName.dispose();
    identityEmail.dispose();
    forgeUrl.dispose();
    forgeToken.dispose();
    forgeSearch.dispose();
    super.dispose();
  }

  void _prefsChanged() {
    if (prefs.diffLayout != _diffLayoutRead) _loadDiff();
    notifyListeners();
  }

  /// Rebuild listeners after a UI-only change.
  void changed() => notifyListeners();

  // MARK: Sending commands

  /// Send a command to the core, then run `andThen` (the caller's own UI
  /// changes). Anything that would close the file editor (or swap what it
  /// edits) while it has unsaved edits waits for a confirmation first: it
  /// returns false then, and `andThen` only runs if the edits are discarded
  /// — "Keep editing" leaves the screen as it was.
  bool send(FfiCommand command, {VoidCallback? andThen}) {
    if (snap.edit?.dirty == true && _leavesEdit(command)) {
      _pendingAfterDiscard = (command, andThen);
      confirm = DiscardEditsConfirm(snap.edit?.path ?? '');
      notifyListeners();
      return false;
    }
    core.send(command: command);
    andThen?.call();
    return true;
  }

  void discardEditsAndContinue() {
    core.send(command: const FfiCommand.cancelEdit());
    // Re-read now (not on the next coalesced pull) so the replayed command
    // sees the edit session gone instead of asking again.
    snap = _readSnapshot();
    final next = _pendingAfterDiscard;
    _pendingAfterDiscard = null;
    if (next != null) send(next.$1, andThen: next.$2);
  }

  /// "Keep editing": the held-back command is dropped — and with it a
  /// repository open waiting to run something (`openThen`).
  void keepEditing() {
    if (_pendingAfterDiscard?.$1 is FfiCommand_OpenRepo) _afterOpen = null;
    _pendingAfterDiscard = null;
  }

  bool _leavesEdit(FfiCommand command) => switch (command) {
        FfiCommand_ShowDiff(:final request) =>
          request is FfiDiffRequest_Unstaged ? request.path != snap.edit?.path : true,
        FfiCommand_CloseDiff() ||
        FfiCommand_CancelEdit() ||
        FfiCommand_SelectCommit() ||
        FfiCommand_SelectWorkingTree() ||
        FfiCommand_CloseDrawer() ||
        FfiCommand_OpenRepo() ||
        FfiCommand_SelectWorkspace() ||
        FfiCommand_EnterWorkspace() ||
        FfiCommand_RemoveRepoFromWorkspace() ||
        FfiCommand_DiscardFile() ||
        FfiCommand_SwitchBranch() ||
        FfiCommand_CheckoutRemote() ||
        FfiCommand_CheckoutCommit() ||
        FfiCommand_CherryPick() ||
        FfiCommand_RevertCommit() ||
        FfiCommand_ResetTo() ||
        FfiCommand_SaveStash() ||
        FfiCommand_ApplyStash() ||
        FfiCommand_MergeInto() ||
        FfiCommand_ShowConflict() ||
        FfiCommand_ResolveConflicts() ||
        FfiCommand_Abort() ||
        FfiCommand_ResolveBlock() ||
        FfiCommand_ResolveFile() ||
        FfiCommand_Pull() ||
        FfiCommand_Sync() =>
          true,
        _ => false,
      };

  // MARK: Navigation & small actions

  void setView(FfiView v) {
    // The pull requests and the actions are re-listed each time they are shown.
    if (v == FfiView.pullRequests || v == FfiView.actions) {
      if (snap.repo == null) return;
      _showView(v);
      v == FfiView.actions ? _refreshActions() : _refreshPulls();
      return;
    }
    // The file browser opens on what was browsed last, else the selected commit, else the working tree.
    if (v == FfiView.files) {
      if (snap.repo == null) return;
      browseFiles(snap.files?.source ??
          switch (snap.selection) {
            FfiSelection_Commit(:final oid) => FfiTreeSource.commit(oid: oid),
            _ => const FfiTreeSource.workingTree(),
          });
      return;
    }
    // "Changes" selects the WIP row: not if that keeps the editor open.
    if (v == FfiView.changes && snap.repo != null && snap.selection is! FfiSelection_WorkingTree) {
      send(const FfiCommand.selectWorkingTree(), andThen: () => _showView(v));
      return;
    }
    _showView(v);
  }

  void _showView(FfiView v) {
    view = v;
    _syncFilesShown();
    final started = _syncChangesShown();
    if (v == FfiView.overview && !started) core.send(command: const FfiCommand.refreshSummaries());
    notifyListeners();
  }

  void openSheet(Sheet? s) {
    sheet = s;
    if (s == null) focusLists();
    notifyListeners();
  }

  void openConfirm(Confirm? c) {
    confirm = c;
    if (c == null) focusLists();
    notifyListeners();
  }

  /// Bring up Settings on a tab.
  void openSettings(SettingsTab tab) {
    settingsTab = tab;
    openSheet(const SettingsSheet());
  }

  void togglePalette([bool? open]) => _showPalette(open ?? !paletteOpen, repositories: false);

  /// ⌘P: the palette narrowed to repositories, closed when it already is.
  void toggleRepositoryPalette() => _showPalette(!paletteRepositories, repositories: true);

  void _showPalette(bool open, {required bool repositories}) {
    paletteOpen = open;
    paletteRepositories = open && repositories;
    if (!open) focusLists();
    notifyListeners();
  }

  void toggleInspector() {
    inspectorShown = !inspectorShown;
    notifyListeners();
  }

  /// Open a file's diff in the center column.
  void showDiff(FfiDiffRequest request) {
    send(FfiCommand.showDiff(request: request), andThen: () {
      diffFocus = true;
      keyPane = KeyPane.files;
      fileCursor = request;
      focusLists();
      notifyListeners();
    });
  }

  /// Back from the diff to the graph (the inspector keeps its selection).
  void closeDiffFocus() {
    void close() {
      diffFocus = false;
      notifyListeners();
    }

    if (snap.edit != null) {
      send(const FfiCommand.cancelEdit(), andThen: close);
    } else {
      close();
    }
  }

  /// Whether `path` is the open repository.
  bool isOpen(String path) {
    final repo = snap.repo?.path;
    if (repo == null) return false;
    return _trimmed(repo) == _trimmed(path);
  }

  static String _trimmed(String p) =>
      p.endsWith('/') || p.endsWith('\\') ? p.substring(0, p.length - 1) : p;

  /// Switches to workspace `index` and opens `repo` there, else its last repository; the active one shows its overview.
  void enterWorkspace(int index, {String? repo}) {
    if (index == snap.activeWorkspace && repo == null) {
      setView(FfiView.overview);
    } else {
      send(FfiCommand.enterWorkspace(index: index, repo: repo));
    }
  }

  void open(String path) {
    send(FfiCommand.openRepo(path: path), andThen: () {
      sheet = null;
      notifyListeners();
    });
  }

  void moveWorkspace(int from, int to) {
    core.send(command: FfiCommand.moveWorkspace(from: from, to: to));
    // Re-read now: a reorderable list must show the new order on the frame of the drop.
    snap = _readSnapshot();
    notifyListeners();
  }

  Future<void> pickRepository() async {
    final path = await getDirectoryPath(confirmButtonText: tr('Choose'));
    if (path != null) open(path);
  }

  Future<void> scanFolder() async {
    final path = await getDirectoryPath(confirmButtonText: tr('Choose'));
    if (path != null) send(FfiCommand.scanFolder(path: path, deep: prefs.deepScan));
  }

  /// Select a commit and scroll the graph to it.
  void reveal(String oid) {
    send(FfiCommand.selectCommit(oid: oid), andThen: () {
      diffFocus = false;
      _toGraph(FfiView.history);
      scrollTarget = oid;
      notifyListeners();
    });
  }

  /// A graph row click. `andThen` runs once it is selected (not if the
  /// unsaved-edits confirmation keeps the editor).
  void select(FfiGraphNode node, {VoidCallback? andThen}) {
    send(node.isWip ? const FfiCommand.selectWorkingTree() : FfiCommand.selectCommit(oid: node.oid), andThen: () {
      diffFocus = false;
      keyPane = KeyPane.graph;
      fileSelection.clear();
      _openFirstOf = null;
      focusLists();
      andThen?.call();
      notifyListeners();
    });
  }

  /// A graph row double click: select it, then open its first file as soon
  /// as its files are known (a commit's details load in the background).
  void openFirstFile(FfiGraphNode node) {
    select(node, andThen: () {
      _openFirstOf = node.isWip ? '' : node.oid;
      _openFirstIfReady();
    });
  }

  /// The row whose first file is to open once loaded ('' = the WIP row).
  String? _openFirstOf;

  void _openFirstIfReady() {
    final wanted = _openFirstOf;
    if (wanted == null) return;
    final ready = switch (snap.selection) {
      FfiSelection_WorkingTree() => wanted.isEmpty,
      FfiSelection_Commit(:final oid) => oid == wanted && snap.commitDetails?.oid == wanted,
      FfiSelection_None() => false,
    };
    if (!ready) return;
    _openFirstOf = null;
    final files = shownFiles();
    if (files.isNotEmpty) openFile(files.first);
  }

  /// What to do once a repository has finished opening (`openThen`).
  (String, VoidCallback)? _afterOpen;

  /// Open the repository at `path` (unless it already is), then send
  /// `command` once it has loaded — transports act on the open repository,
  /// and opening is asynchronous. Dropped if another repository opens instead.
  void openThen(String path, FfiCommand command) => _openThenDo(path, () => send(command));

  void _openThenDo(String path, VoidCallback then) {
    if (isOpen(path)) {
      then();
      return;
    }
    _afterOpen = (path, then);
    open(path);
  }

  // MARK: Inspector tabs, repo status, diff navigation

  /// Files in the working tree (staged + unstaged).
  /// How many files changed (a partly staged file counts once).
  int get changeCount => changeItems().length;

  /// The changes in progress as one list, by path: each file once, with its
  /// staged and / or unstaged side.
  List<ChangeItem> changeItems() {
    final status = snap.status;
    if (identical(status, _itemsOf)) return _items;
    final byPath = <String, ChangeItem>{};
    for (final e in status.staged) {
      byPath[e.path] = ChangeItem(e.path, staged: e);
    }
    for (final e in status.unstaged) {
      byPath[e.path] = ChangeItem(e.path, staged: byPath[e.path]?.staged, unstaged: e);
    }
    _itemsOf = status;
    return _items = byPath.values.toList()..sort((a, b) => a.path.compareTo(b.path));
  }

  FfiStatus? _itemsOf;
  List<ChangeItem> _items = const [];

  /// The changes split by side, each file once per side it has changes on
  /// (a partly staged file is in both): what is left to stage, then what is
  /// staged — the inspector's two sections. Each item holds one side only.
  (List<ChangeItem>, List<ChangeItem>) changeSides() {
    final status = snap.status;
    if (identical(status, _sidesOf)) return _sides;
    int byPath(ChangeItem a, ChangeItem b) => a.path.compareTo(b.path);
    _sidesOf = status;
    return _sides = (
      [for (final e in status.unstaged) ChangeItem(e.path, unstaged: e)]..sort(byPath),
      [for (final e in status.staged) ChangeItem(e.path, staged: e)]..sort(byPath),
    );
  }

  FfiStatus? _sidesOf;
  (List<ChangeItem>, List<ChangeItem>) _sides = (const [], const []);

  /// The list keys of the two sections (their folded folders are kept apart).
  static const unstagedListKey = 'unstaged';
  static const stagedListKey = 'staged';
  static const filesListKey = 'files';

  /// The changes' rows in the order shown: the unstaged section, then the
  /// staged one (tree view: depth-first).
  List<FfiDiffRequest> shownChanges() {
    final (unstaged, staged) = changeSides();
    return [
      if (!foldedChangeSections.contains(unstagedListKey))
        for (final i in _shownOrder(unstaged, (i) => i.path, unstagedListKey)) i.request,
      if (!foldedChangeSections.contains(stagedListKey))
        for (final i in _shownOrder(staged, (i) => i.path, stagedListKey)) i.request,
    ];
  }

  /// The changes in progress in the inspector (the WIP row selected), then
  /// `andThen` (not if the unsaved-edits confirmation keeps the editor).
  void showChangesTab({VoidCallback? andThen}) {
    void shown() {
      andThen?.call();
      notifyListeners();
    }

    if (snap.selection is! FfiSelection_WorkingTree) {
      send(const FfiCommand.selectWorkingTree(), andThen: shown);
    } else {
      shown();
    }
  }

  /// The workspace summary of the repository at `path` (null until loaded).
  FfiRepoSummary? summaryFor(String path) {
    final want = _trimmed(path);
    for (final row in snap.overview) {
      if (_trimmed(row.path) == want) return row.summary;
    }
    return null;
  }

  /// Whether a repository needs the user: something to pull or push, local
  /// changes, conflicts, an operation in progress, or an error.
  static bool needsAttention(FfiOverviewRow row) {
    final s = row.summary;
    if (row.error != null) return true;
    if (s == null) return false;
    return s.behind > 0 || s.ahead > 0 || s.conflicts > 0 || s.blocked || s.operation != null;
  }

  /// Repositories of the active workspace that need the user.
  int get attentionCount => snap.overview.where(needsAttention).length;

  /// The files the diff on screen can step through (the list it was opened
  /// from) and its position in it: the changes in progress, or the commit's
  /// files.
  (List<FfiDiffRequest>, int) diffSiblings() {
    final req = snap.diffRequest;
    final List<FfiDiffRequest> list = switch (req) {
      FfiDiffRequest_Unstaged() || FfiDiffRequest_Staged() => shownChanges(),
      FfiDiffRequest_Commit(:final oid) => [
          for (final f in snap.commitDetails?.files ?? const <FfiFileChange>[])
            FfiDiffRequest.commit(oid: oid, path: f.path),
        ],
      null => const [],
    };
    return (list, req == null ? -1 : list.indexOf(req));
  }

  /// Show the previous (`delta < 0`) or next file of `diffSiblings()`.
  void showAdjacentDiff(int delta) {
    final (list, i) = diffSiblings();
    final j = i + delta;
    if (i < 0 || j < 0 || j >= list.length) return;
    showDiff(list[j]);
  }

  /// Single click previews the branch's tip; a second click within 400ms checks it out.
  void branchClicked(FfiBranch branch) {
    final last = _lastBranchClick;
    final now = DateTime.now();
    if (last != null && last.$1 == branch.name && now.difference(last.$2).inMilliseconds < 400) {
      _lastBranchClick = null;
      send(branch.kind == FfiBranchKind.remote
          ? FfiCommand.checkoutRemote(name: branch.name)
          : FfiCommand.switchBranch(name: branch.name));
      return;
    }
    _lastBranchClick = (branch.name, now);
    final target = branch.target;
    if (target != null) reveal(target);
  }

  void copy(String text) => Clipboard.setData(ClipboardData(text: text));

  /// Escape peels back one layer: palette, editor, the pushed diff, then the selection.
  void escape() {
    if (paletteOpen) {
      paletteOpen = false;
      focusLists();
    } else if (findOpen && findFocus.hasFocus) {
      findOpen = false;
      focusLists();
    } else if (snap.edit != null) {
      // Deferred behind the unsaved-edits confirmation when dirty.
      send(const FfiCommand.cancelEdit());
    } else if (diffFocus) {
      diffFocus = false;
    } else if (findOpen) {
      findOpen = false;
    } else if (view != FfiView.overview && snap.selection is! FfiSelection_None) {
      send(const FfiCommand.closeDrawer());
    }
    notifyListeners();
  }

  // MARK: Keyboard navigation

  /// Holds the focus when no field does: the list keys (↑ ↓ ← → Return
  /// Space) only act while it has it, so they never steal from a text field
  /// or a focused button.
  final keyFocus = FocusNode(debugLabel: 'lists');

  /// The commit message field (⇧⌘C).
  final composerFocus = FocusNode(debugLabel: 'composer');

  /// Which list the keys drive: the graph, or the inspector's files (→ / ←).
  KeyPane keyPane = KeyPane.graph;

  /// The file the keys are on, in the inspector's lists (shown while
  /// `keyPane` is `files`).
  FfiDiffRequest? fileCursor;

  /// The pending `scrollTarget` only needs to come into view (a key step),
  /// not to be centered (a jump from elsewhere).
  bool scrollNearest = false;

  /// Whether the keys drive the files: asked for, or the diff is on screen
  /// (the graph is behind it).
  bool get keysOnFiles => keyPane == KeyPane.files || diffFocus;

  bool isFileCursor(FfiDiffRequest request) => keyPane == KeyPane.files && fileCursor == request;

  /// Give the focus back to the lists (a row was clicked, an overlay closed).
  void focusLists() => keyFocus.requestFocus();

  /// `items` in the order their list shows them: as given, or depth-first
  /// through the folder tree (skipping collapsed folders) in tree view.
  List<T> _shownOrder<T>(List<T> items, String Function(T) pathOf, String listKey) {
    if (!prefs.fileTree) return items;
    final collapsed = {
      for (final key in collapsedFileFolders)
        if (key.startsWith('$listKey:')) key.substring(listKey.length + 1),
    };
    return [
      for (final row in flattenTree(buildFileTree(items, pathOf), collapsed))
        if (!row.node.isFolder) row.node.item as T,
    ];
  }

  /// The inspector's files, top to bottom: the changes in progress for the
  /// WIP row (and while nothing is selected: the inspector shows them then),
  /// the commit's files for a commit.
  ///
  /// Cached by what it is built from (the selection, the status or the
  /// commit's details, the tree view and its folded folders).
  List<FfiDiffRequest> shownFiles() {
    final selection = snap.selection;
    final key = (
      selection,
      selection is FfiSelection_Commit ? snap.commitDetails : snap.status,
      prefs.fileTree,
      _foldersRev,
    );
    final cached = _shownFilesCache;
    if (cached != null && cached.$1 == key) return cached.$2;
    final files = switch (selection) {
      FfiSelection_WorkingTree() || FfiSelection_None() => shownChanges(),
      FfiSelection_Commit(:final oid) => [
          for (final f in _shownOrder(snap.commitDetails?.files ?? const <FfiFileChange>[], (f) => f.path, 'commit'))
            FfiDiffRequest.commit(oid: oid, path: f.path),
        ],
    };
    _shownFilesCache = (key, List<FfiDiffRequest>.unmodifiable(files));
    return _shownFilesCache!.$2;
  }

  ((FfiSelection, Object?, bool, int), List<FfiDiffRequest>)? _shownFilesCache;

  /// Whether the diff on screen is `request` (one side of a changed file).
  bool isChangeOpen(FfiDiffRequest request) => diffFocus && snap.diffRequest == request;

  /// After the status moved: a file that was staged or unstaged changed
  /// sides, so the cursor and the picked files follow it by path (and let go
  /// of the files that are gone).
  void _followChanges() {
    final items = {for (final i in changeItems()) i.path: i};
    FfiDiffRequest? follow(FfiDiffRequest request) {
      if (request is FfiDiffRequest_Commit) return request;
      final item = items[request.path];
      if (item == null) return null;
      final still = request is FfiDiffRequest_Staged ? item.staged != null : item.unstaged != null;
      return still ? request : item.request;
    }

    final cursor = fileCursor;
    if (cursor != null) fileCursor = follow(cursor);
    if (fileSelection.isNotEmpty) {
      final followed = [for (final r in fileSelection) ?follow(r)];
      fileSelection
        ..clear()
        ..addAll(followed);
    }
  }

  /// ↑ / ↓ in the graph: the previous / next row (the first one when
  /// nothing is selected), brought into view.
  void stepSelection(int delta) {
    final nodes = graph.nodes;
    if (nodes.isEmpty) return;
    final current = switch (snap.selection) {
      FfiSelection_WorkingTree() => nodes.indexWhere((n) => n.isWip),
      FfiSelection_Commit(:final oid) => nodes.indexWhere((n) => n.oid == oid),
      FfiSelection_None() => -1,
    };
    final next = current < 0 ? 0 : (current + delta).clamp(0, nodes.length - 1);
    if (next == current) return;
    select(nodes[next], andThen: () {
      scrollTarget = nodes[next].oid;
      scrollNearest = true;
    });
  }

  /// ↑ / ↓ in the files: move the cursor; with the diff on screen, show
  /// that file.
  void stepFile(int delta) {
    final files = shownFiles();
    if (files.isEmpty) return;
    var current = fileCursor == null ? -1 : files.indexOf(fileCursor!);
    if (current < 0 && diffFocus && snap.diffRequest != null) current = files.indexOf(snap.diffRequest!);
    final next = current < 0 ? (delta > 0 ? 0 : files.length - 1) : (current + delta).clamp(0, files.length - 1);
    if (diffFocus && next != current) {
      // openFile moves the cursor once the file opens (not if the editor stays).
      openFile(files[next]);
    } else {
      keyPane = KeyPane.files;
      fileCursor = files[next];
      notifyListeners();
    }
  }

  /// → : the keys go to the inspector's files.
  void focusFiles() {
    final files = shownFiles();
    if (files.isEmpty) return;
    inspectorShown = true;
    keyPane = KeyPane.files;
    if (fileCursor == null || !files.contains(fileCursor)) fileCursor = files.first;
    notifyListeners();
  }

  /// ← : back to the graph (popping the diff first).
  void focusGraph() {
    if (snap.edit != null) return;
    keyPane = KeyPane.graph;
    diffFocus = false;
    notifyListeners();
  }

  /// Return: on a graph row, open its first file; on a file, open it.
  void activate() {
    if (!keysOnFiles) {
      final files = shownFiles();
      if (files.isNotEmpty) openFile(files.first);
      return;
    }
    final cursor = fileCursor;
    if (cursor != null && shownFiles().contains(cursor)) openFile(cursor);
  }

  /// What a click on a file does: its diff — or, for a conflicted file, the
  /// conflict to resolve.
  void openFile(FfiDiffRequest request) {
    final conflicted = request is FfiDiffRequest_Unstaged && isConflicted(request.path);
    if (!conflicted) return showDiff(request);
    send(FfiCommand.showConflict(path: request.path), andThen: () {
      keyPane = KeyPane.files;
      fileCursor = request;
      notifyListeners();
    });
  }

  /// Space on a working-tree file: tick it (stage) or untick it (unstage).
  /// The file stays where it is in the list and the cursor steps to the next
  /// one, so Space again takes that one.
  void toggleStageAtCursor() {
    final cursor = fileCursor;
    if (!keysOnFiles || cursor == null || cursor is FfiDiffRequest_Commit) return;
    if (snap.selection is FfiSelection_Commit) return;
    if (fileSelection.length > 1 && fileSelection.contains(cursor)) {
      setStaged(actingOn(cursor), cursor is FfiDiffRequest_Unstaged);
      return;
    }
    final files = shownFiles();
    final at = files.indexOf(cursor);
    if (at < 0 || isConflicted(cursor.path)) return;
    setStaged([cursor], cursor is FfiDiffRequest_Unstaged);
    if (at + 1 < files.length) {
      fileCursor = files[at + 1];
      if (diffFocus) return openFile(files[at + 1]);
    }
    notifyListeners();
  }

  // MARK: Picking several files (⌘-click, ⇧-click), staging them together

  /// The working-tree files picked together: the menu, Space and a checkbox
  /// act on all of them.
  final Set<FfiDiffRequest> fileSelection = {};

  bool isFileSelected(FfiDiffRequest request) => fileSelection.contains(request);

  bool isConflicted(String path) =>
      snap.status.unstaged.any((e) => e.path == path && e.change == FfiChangeKind.conflicted);

  /// A click on a working-tree file: plain opens it; ⌘ (Ctrl off macOS)
  /// adds it to / removes it from the picked files; ⇧ picks everything from
  /// the last clicked file to this one.
  void fileClicked(FfiDiffRequest request) {
    final keys = HardwareKeyboard.instance;
    final anchor = fileCursor;
    if (keys.isShiftPressed) {
      final files = shownFiles();
      final to = files.indexOf(request);
      final from = anchor == null ? -1 : files.indexOf(anchor);
      fileSelection
        ..clear()
        ..addAll(from < 0 || to < 0 ? [request] : files.sublist(from < to ? from : to, (from < to ? to : from) + 1));
      // The anchor stays where it was, so another ⇧-click re-ranges from it.
      if (from < 0) fileCursor = request;
    } else if (keys.isMetaPressed || keys.isControlPressed) {
      // The file the keys (or the diff) were on is the first one picked.
      if (fileSelection.isEmpty && anchor != null && anchor != request && keysOnFiles && shownFiles().contains(anchor)) {
        fileSelection.add(anchor);
      }
      if (!fileSelection.remove(request)) fileSelection.add(request);
      fileCursor = request;
    } else {
      fileSelection.clear();
      return openFile(request);
    }
    keyPane = KeyPane.files;
    focusLists();
    notifyListeners();
  }

  void clearFileSelection() {
    if (fileSelection.isEmpty) return;
    fileSelection.clear();
    notifyListeners();
  }

  /// What an action on `request` applies to: the picked files when it is
  /// one of several (in list order), else just it.
  List<FfiDiffRequest> actingOn(FfiDiffRequest request) {
    if (fileSelection.length < 2 || !fileSelection.contains(request)) return [request];
    final shown = shownFiles().where(fileSelection.contains).toList();
    return shown.isEmpty ? [request] : shown;
  }

  /// Stage (`staged`) or unstage `files`; the ones already there, and
  /// conflicted files (left to the resolver), are skipped.
  void setStaged(List<FfiDiffRequest> files, bool staged) {
    for (final file in files) {
      switch (file) {
        case FfiDiffRequest_Unstaged(:final path) when staged && !isConflicted(path):
          send(FfiCommand.stageFile(path: path));
        case FfiDiffRequest_Staged(:final path) when !staged:
          send(FfiCommand.unstageFile(path: path));
        default:
      }
    }
    fileSelection.clear();
    notifyListeners();
  }

  /// ⇧⌘C: the WIP row's changes, the caret in the commit message.
  void focusComposer() {
    if (snap.repo == null) return;
    showChangesTab(andThen: () {
      _toGraph(FfiView.changes);
      inspectorShown = true;
      _focusComposerSoon();
    });
  }

  void _focusComposerSoon() {
    // The composer may only be built by the next frames (tab switch).
    var tries = 0;
    void focus(Duration _) {
      if (_disposed) return;
      if (composerFocus.context != null) {
        composerFocus.requestFocus();
      } else if (++tries < 20) {
        WidgetsBinding.instance.addPostFrameCallback(focus);
        WidgetsBinding.instance.scheduleFrame();
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(focus);
  }

  // MARK: Find in the graph (⌘F)

  bool findOpen = false;
  final findQuery = TextEditingController();
  final findFocus = FocusNode(debugLabel: 'find');
  (int, String, Set<String>, List<int>)? _findCache;

  /// The loaded commits matching the query (summary, author, SHA prefix),
  /// as graph rows top to bottom; empty without a query.
  List<int> get findRows => _findResult().$4;

  /// The same, as oids (for the rows to dim the others).
  Set<String> get findOids => _findResult().$3;

  bool get findActive => findOpen && findQuery.text.trim().isNotEmpty;

  (int, String, Set<String>, List<int>) _findResult() {
    final q = findOpen ? findQuery.text.trim().toLowerCase() : '';
    final cached = _findCache;
    if (cached != null && cached.$1 == graphVersion && cached.$2 == q) return cached;
    final rows = <int>[];
    final oids = <String>{};
    if (q.isNotEmpty) {
      final nodes = graph.nodes;
      for (var i = 0; i < nodes.length; i++) {
        final n = nodes[i];
        if (n.isWip) continue;
        final author = graph.authorOf(n);
        if (n.summary.toLowerCase().contains(q) ||
            author.name.toLowerCase().contains(q) ||
            author.email.toLowerCase().contains(q) ||
            n.oid.startsWith(q)) {
          rows.add(i);
          oids.add(n.oid);
        }
      }
    }
    return _findCache = (graphVersion, q, oids, rows);
  }

  /// The selected commit's position among the matches (-1 when it isn't one).
  int get findPosition {
    final selection = snap.selection;
    if (selection is! FfiSelection_Commit) return -1;
    final rows = findRows;
    for (var i = 0; i < rows.length; i++) {
      if (graph.nodes[rows[i]].oid == selection.oid) return i;
    }
    return -1;
  }

  void openFind() {
    if (snap.repo == null || snap.edit != null) return;
    _toGraph(FfiView.history);
    diffFocus = false;
    findOpen = true;
    findQuery.selection = TextSelection(baseOffset: 0, extentOffset: findQuery.text.length);
    notifyListeners();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) findFocus.requestFocus();
    });
  }

  void closeFind() {
    findOpen = false;
    notifyListeners();
    focusLists();
  }

  /// Jump to the next (`delta > 0`) or previous match from the selected
  /// row, wrapping around.
  void findStep(int delta) {
    final rows = findRows;
    if (rows.isEmpty) return;
    final nodes = graph.nodes;
    final selection = snap.selection;
    final from = selection is FfiSelection_Commit ? nodes.indexWhere((n) => n.oid == selection.oid) : -1;
    int target;
    if (delta > 0) {
      target = rows.firstWhere((r) => r > from, orElse: () => rows.first);
    } else {
      target = rows.lastWhere((r) => r < from || from < 0, orElse: () => rows.last);
    }
    send(FfiCommand.selectCommit(oid: nodes[target].oid), andThen: () {
      scrollTarget = nodes[target].oid;
      scrollNearest = false;
      notifyListeners();
    });
  }

  // MARK: Editor

  void editorChanged() {
    final edit = snap.edit;
    if (edit == null || edit.saving) return;
    final dirty = _differs(editorText.text, _editBaseNormalized);
    if (dirty != edit.dirty) core.send(command: FfiCommand.editDirty(dirty: dirty));
  }

  /// The edited file's text as loaded, CRLF folded (once per edit session).
  String _editBaseNormalized = '';

  /// Whether `text` differs from `base` (already normalized) once its CRLFs
  /// are folded — without copying the buffer when it has none.
  static bool _differs(String text, String base) {
    if (identical(text, base)) return false;
    if (!text.contains('\r')) return text != base;
    return _normalized(text) != base;
  }

  void saveEdit() {
    final edit = snap.edit;
    if (edit == null || !edit.dirty || edit.saving) return;
    core.send(command: FfiCommand.saveEdit(text: editorText.text));
  }

  static String _normalized(String s) => s.replaceAll('\r\n', '\n');

  // MARK: Identity form

  void _setIdentityForm(FfiIdentity identity) {
    identityName.text = identity.name;
    identityEmail.text = identity.email;
  }

  FfiIdentity get identityForm =>
      FfiIdentity(name: identityName.text.trim(), email: identityEmail.text.trim());

  void resetIdentityForm() => _setIdentityForm(snap.defaultIdentity);

  // MARK: Credentials

  void answerCredentials({required String username, required String secret, required bool remember}) {
    sheet = null;
    core.send(
      command: FfiCommand.answerCredentials(
        answer: FfiCredentialAnswer(username: username, secret: secret, remember: remember),
      ),
    );
    notifyListeners();
  }

  void cancelCredentials() {
    sheet = null;
    core.send(command: const FfiCommand.answerCredentials());
    notifyListeners();
  }

  // MARK: Updates from the core

  void _onSignal(CoreSignal signal) {
    switch (signal) {
      case CoreSignal_Change():
        // A burst of changes (transfer progress, watcher events) collapses
        // into one pull per ~2 frames — it reads the latest state anyway.
        if (_pullTimer != null || _disposed) return;
        _pullTimer = Timer(const Duration(milliseconds: 33), () {
          _pullTimer = null;
          if (!_disposed) _pull();
        });
      case CoreSignal_Event(:final field0):
        _handle(field0);
    }
  }

  /// The revisions of the long snapshot lists held in `snap` (refs, status,
  /// commit details): each is re-read only when the core's moves.
  BigInt? _refsRev;
  BigInt? _statusRev;
  BigInt? _detailsRev;

  /// The state, re-reading the long lists only when their revision moved:
  /// a light read first (revisions, repo, workspaces, transfer…), then the
  /// lists that changed. A list whose revision moves between the two reads
  /// keeps its old copy and old revision — that change has signalled, so
  /// the next pull fetches it.
  FfiSnapshot _readSnapshot() {
    final light = core.snapshotParts(refs: false, status: false, details: false);
    // Nothing moved since `snap` was read: keep it (and its identity).
    if (light.revision == snap.revision) return snap;
    final refs = light.refsRev != _refsRev;
    final status = light.statusRev != _statusRev;
    final details = light.detailsRev != _detailsRev;
    final s = refs || status || details
        ? core.snapshotParts(refs: refs, status: status, details: details)
        : light;
    if (refs) _refsRev = s.refsRev;
    if (status) _statusRev = s.statusRev;
    if (details) _detailsRev = s.detailsRev;
    final old = snap;
    return FfiSnapshot(
      revision: s.revision,
      graphRev: s.graphRev,
      diffRev: s.diffRev,
      refsRev: refs ? s.refsRev : old.refsRev,
      statusRev: status ? s.statusRev : old.statusRev,
      detailsRev: details ? s.detailsRev : old.detailsRev,
      changesRev: s.changesRev,
      filesRev: s.filesRev,
      fileRev: s.fileRev,
      pullsRev: s.pullsRev,
      pullRev: s.pullRev,
      actionsRev: s.actionsRev,
      runRev: s.runRev,
      workspaces: s.workspaces,
      activeWorkspace: s.activeWorkspace,
      overview: s.overview,
      bulk: s.bulk,
      repo: s.repo,
      identity: s.identity,
      defaultIdentity: s.defaultIdentity,
      fetchPrune: s.fetchPrune,
      branches: refs ? s.branches : old.branches,
      tags: refs ? s.tags : old.tags,
      stashes: refs ? s.stashes : old.stashes,
      status: status ? s.status : old.status,
      ongoing: s.ongoing,
      refFilter: s.refFilter,
      selection: s.selection,
      commitDetails: details ? s.commitDetails : old.commitDetails,
      diffRequest: s.diffRequest,
      conflict: s.conflict,
      edit: s.edit,
      files: s.files,
      pulls: s.pulls,
      actions: s.actions,
      amend: s.amend,
      amendBase: s.amendBase,
      rebase: s.rebase,
      rebaseRunning: s.rebaseRunning,
      transfer: s.transfer,
      busy: s.busy,
      forges: s.forges,
      forgeConnecting: s.forgeConnecting,
      windowFocused: s.windowFocused,
      watcherOk: s.watcherOk,
      update: s.update,
    );
  }

  /// Re-read the state; the graph and diff only when their revision moved.
  /// A pull of a revision already applied changes nothing: it returns early
  /// without notifying.
  void _pull({bool full = false}) {
    snap = _readSnapshot();
    if (!full && snap.revision == _pulledRev) return;
    _pulledRev = snap.revision;
    if (full || snap.graphRev != _graphRev) {
      _graphRev = snap.graphRev;
      _loadGraph();
    }
    if (full || snap.diffRev != _diffRev) {
      _diffRev = snap.diffRev;
      _loadDiff();
    }
    if (!identical(snap.status, _itemsOf)) _followChanges();
    // A command waiting for its repository (`openThen`): send it once that
    // repository is open; drop it if a different one opened.
    final pending = _afterOpen;
    if (pending != null && snap.repo != null && snap.repo!.path != _repoPath) {
      _afterOpen = null;
      if (isOpen(pending.$1)) pending.$2();
    }
    // A conflict to resolve pushes the diff column; a diff that went away pops it.
    if (snap.conflict?.path != _conflictPath) {
      _conflictPath = snap.conflict?.path;
      if (_conflictPath != null) diffFocus = true;
    }
    if (snap.repo == null || (snap.diffRequest == null && snap.conflict == null)) diffFocus = false;
    // A repository that just opened lands on its graph.
    if (snap.repo?.path != _repoPath) {
      _repoPath = snap.repo?.path;
      if (_repoPath != null) view = FfiView.history;
    }
    // On the repo screen, the WIP row selected means "changes"; the file browser stays while the core shows it.
    final paneShown =
        (view == FfiView.files && snap.files != null) || view == FfiView.pullRequests || view == FfiView.actions;
    if (view != FfiView.overview && !paneShown) {
      view = snap.selection is FfiSelection_WorkingTree ? FfiView.changes : FfiView.history;
    }
    _syncChangesShown();
    if (full || snap.filesRev != _filesRev) {
      _filesRev = snap.filesRev;
      _loadFiles();
    }
    if (full || snap.fileRev != _fileRev) {
      _fileRev = snap.fileRev;
      _loadOpenFile();
    }
    if (full || snap.changesRev != _changesRev) {
      _changesRev = snap.changesRev;
      _loadChanges();
    }
    if (full || snap.pullsRev != _pullsRev) {
      _pullsRev = snap.pullsRev;
      _loadPulls();
    }
    if (full || snap.pullRev != _pullRev) {
      _pullRev = snap.pullRev;
      _loadPullDetail();
    }
    if (full || snap.actionsRev != _actionsRev) {
      _actionsRev = snap.actionsRev;
      _loadActions();
    }
    if (full || snap.runRev != _runRev) {
      _runRev = snap.runRev;
      _loadRunDetail();
    }
    // A different file starts on its preview (for SVGs: not the source).
    final path = snap.diffRequest?.path;
    if (path != _diffPath) {
      if (path != null) diffShowSource = false;
      _diffPath = path;
    }
    // The editor buffer follows the core's edit session.
    if (snap.edit?.path != _editPath) {
      _editPath = snap.edit?.path;
      final base = snap.edit == null ? '' : core.editText() ?? '';
      _editBaseNormalized = _normalized(base);
      editorText.text = base;
    }
    // Picked files that left their list (staged, committed…) are dropped.
    if (fileSelection.isNotEmpty) {
      final shown = shownFiles().toSet();
      fileSelection.retainWhere(shown.contains);
    }
    _openFirstIfReady();
    // A rebase plan that's gone (ran, or was dropped) closes its editor.
    if (sheet is RebaseSheet && snap.rebase == null) sheet = null;
    notifyListeners();
  }

  /// The graph revision `graph` holds (what `graph_since` builds on).
  BigInt _graphHeld = BigInt.zero;

  /// Pull the graph rows that changed since the revision held: after a
  /// "load more" that is the new page only, not the whole log again. A load
  /// superseded by a newer one is dropped (both build on the same held rows).
  Future<void> _loadGraph() async {
    final load = ++_graphLoad;
    final page = await core.graphSince(knownRev: _graphHeld);
    if (_disposed || load != _graphLoad) return; // superseded
    final start = page.start;
    if (start > graph.nodes.length) {
      // Shouldn't happen (the core only keeps rows we hold); re-read it all.
      _graphHeld = BigInt.zero;
      _loadGraph();
      return;
    }
    graph = FfiGraph(
      nodes: start == 0 ? page.nodes : [...graph.nodes.take(start), ...page.nodes],
      authors: page.authors,
      laneCount: page.laneCount,
      hasMore: page.hasMore,
    );
    _graphHeld = page.rev;
    // Only the tiles the new rows reach are laid out again.
    graphLayout = start == 0 ? GraphLayout(graph) : GraphLayout.extend(graphLayout, graph, start);
    graphVersion++;
    notifyListeners();
  }

  Future<void> _loadDiff() async {
    final load = ++_diffLoad;
    _diffLayoutRead = diffLayout;
    final d = await core.diff(layout: diffLayout.ffi);
    if (_disposed || load != _diffLoad) return;
    diff = d;
    unifiedRows = d == null ? const [] : UnifiedRow.flatten(d);
    diffImages = DecodedImages(d?.image);
    notifyListeners();
  }

  void _handle(FfiEvent event) {
    switch (event) {
      case FfiEvent_Notify(:final kind, :final text):
        // The repository a command waits for (`openThen`) failed to open:
        // drop the command, or a later manual open would run it.
        if (kind == FfiNoticeKind.error && text.startsWith("Couldn't open repository")) _afterOpen = null;
        notify(kind, CoreText.translate(text));
      case FfiEvent_Navigate(view: final v):
        view = v;
        if (v == FfiView.overview) diffFocus = false;
        _syncFilesShown();
        _syncChangesShown();
      case FfiEvent_RepoSwitched():
        scrollTarget = null;
        scrollToTop = true;
        _forgetBrowsedFolders();
      case FfiEvent_RepoClosed():
        _forgetBrowsedFolders();
      case FfiEvent_WorkspaceSelected(:final changed):
        paletteOpen = false;
        if (changed) overviewFilter = OverviewFilter.all;
      case FfiEvent_IdentityDetected(:final identity):
        _setIdentityForm(identity);
      case FfiEvent_ComposerPrefill(:final text):
        if (commitMessage.text.trim().isEmpty) commitMessage.text = text;
      case FfiEvent_ComposerClearIf(:final text):
        if (commitMessage.text.trim() == text.trim()) commitMessage.clear();
      case FfiEvent_ComposerClear():
        commitMessage.clear();
      case FfiEvent_AutoStashNeeded(:final target):
        confirm = AutoStashConfirm(target);
      case FfiEvent_ForcePushNeeded(:final branch):
        confirm = ForcePushConfirm(branch);
      case FfiEvent_CredentialsNeeded(:final target, :final ssh, :final username):
        sheet = CredentialsSheet(target: target, ssh: ssh, username: username);
      case FfiEvent_CredentialsClosed():
        // The transport stopped waiting: no answer is expected any more.
        if (sheet is CredentialsSheet) sheet = null;
      case FfiEvent_RebaseEditorOpened():
        sheet = const RebaseSheet();
      case FfiEvent_RebaseEditorClosed():
        if (sheet is RebaseSheet) sheet = null;
      case FfiEvent_ConflictsFound(:final op, :final files):
        confirm = ResolveConflictsConfirm(op, files);
      case FfiEvent_ForgeConnected(:final account):
        forgeToken.clear();
        forgeUrl.clear();
        cloneAccount = account;
      case FfiEvent_UpdateAvailable():
        sheet ??= const UpdateSheet();
      case FfiEvent_Relaunch():
        exit(0);
    }
    notifyListeners();
  }

  void notify(FfiNoticeKind kind, String text) {
    // Re-posting the same message refreshes it instead of stacking a duplicate.
    toasts.removeWhere((t) => t.kind == kind && t.text == text);
    final toast = Toast(id: ++_nextToast, kind: kind, text: text);
    toasts.add(toast);
    if (toasts.length > 4) toasts.removeAt(0);
    for (final gone in _toastTimers.keys.where((id) => !toasts.any((t) => t.id == id)).toList()) {
      _toastTimers.remove(gone)?.cancel();
    }
    if (kind != FfiNoticeKind.error) {
      _toastTimers[toast.id] = Timer(const Duration(seconds: 4), () {
        _toastTimers.remove(toast.id);
        if (_disposed) return;
        toasts.removeWhere((t) => t.id == toast.id);
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void dismissToast(int id) {
    _toastTimers.remove(id)?.cancel();
    toasts.removeWhere((t) => t.id == id);
    notifyListeners();
  }

  void focusChanged(bool focused) =>
      core.send(command: FfiCommand.windowFocused(focused: focused));

  void _startTimers() {
    // Without a filesystem watcher, poll the working tree while focused.
    _timers.add(Timer.periodic(const Duration(seconds: 2), (_) {
      if (!snap.watcherOk && snap.windowFocused && snap.repo != null && view != FfiView.overview) {
        core.send(command: const FfiCommand.pollWorkingTree());
      }
    }));
    // Keep the overview fresh while it's on screen.
    _timers.add(Timer.periodic(const Duration(seconds: 60), (_) {
      if (view == FfiView.overview && snap.windowFocused) {
        core.send(command: const FfiCommand.refreshSummaries());
      }
    }));
    // The side-by-side changes follow edits made elsewhere (only the open
    // repository is watched): re-read them more often while they show.
    _timers.add(Timer.periodic(const Duration(seconds: 15), (_) {
      if (_changesShown && snap.windowFocused) core.send(command: const FfiCommand.refreshSummaries());
    }));
    // Follow the runs while one is running or was just started.
    _timers.add(Timer.periodic(const Duration(seconds: 10), (_) {
      if (view == FfiView.actions && snap.windowFocused && snap.actions?.loading == false && _runsMoving) {
        _refreshActions(workflows: false);
      }
    }));
  }
}
