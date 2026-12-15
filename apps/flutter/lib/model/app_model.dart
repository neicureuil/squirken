/// The Flutter shell around the Rust core — the counterpart of the macOS
/// app's `AppModel`. The core owns the domain state (pulled as `snap`,
/// `graph`, `diff` when it reports a change); this class owns only what is
/// about the screen: the current view, sheets and confirmations, form
/// buffers, the commit message and editor text, toasts and the palette.
library;

import 'dart:async';
import 'dart:io' show exit;

import 'package:file_selector/file_selector.dart' show getDirectoryPath;
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../bridge.dart';
import '../core_text.dart';
import '../l10n/l10n.dart';
import '../ui/graph/graph_layout.dart';
import '../ui/syntax_controller.dart';
import 'diff_rows.dart';
import 'file_tree.dart';
import 'loads.dart';
import 'prefs.dart';
import 'ui_types.dart';

export 'ui_types.dart';

part 'app_model_changes.dart';
part 'app_model_files.dart';
part 'app_model_find.dart';
part 'app_model_forge.dart';
part 'app_model_keys.dart';
part 'app_model_toasts.dart';

/// What every part of the model shares: the core, the state pulled from it, what the screen shows.
abstract class _ModelBase extends ChangeNotifier {
  _ModelBase(this.core, this.prefs) : snap = core.snapshot();

  final CoreHandle core;
  final UiPrefs prefs;

  // MARK: Core state (pulled)

  /// Everything cheap, re-read on each change.
  FfiSnapshot snap;

  /// The long lists, each re-read when its revision moves.
  FfiRefs refs = const FfiRefs(branches: [], tags: [], stashes: [], worktrees: []);
  FfiStatus status = const FfiStatus(staged: [], unstaged: []);
  FfiCommitDetails? commitDetails;

  /// The conflicted file on screen (re-read when `diffRev` moves).
  FfiConflictFile? conflict;

  CommitGraph graph = CommitGraph.empty;

  /// The graph's lanes and dots, bucketed per tile: rebuilt with `graph`.
  GraphLayout graphLayout = GraphLayout.empty();

  /// Bumped whenever `graph` is replaced (cheap identity for painters).
  int graphVersion = 0;

  // MARK: What the screen shows

  /// `overview` shows the workspace dashboard; `history` and `changes` both
  /// show the repo screen (`changes` = the WIP row is selected), `files` its file browser.
  FfiView view = FfiView.overview;

  /// The center column shows the diff instead of the graph. Set by a file
  /// click (or a conflict opening), cleared by Back / Esc / a new selection.
  bool diffFocus = false;
  bool inspectorShown = true;

  /// A graph row to bring into view (sidebar ref clicks); the graph consumes it.
  String? scrollTarget;

  /// The pending `scrollTarget` only needs to come into view (a key step),
  /// not to be centered (a jump from elsewhere).
  bool scrollNearest = false;

  /// Set once disposed: late async results and timers do nothing then.
  bool _disposed = false;

  bool send(FfiCommand command, {VoidCallback? andThen});

  /// `latest.run(read, apply)`, then a rebuild; nothing once disposed.
  Future<void> _load<T>(Latest latest, Future<T> Function() read, void Function(T) apply) =>
      latest.run(read, (value) {
        if (_disposed) return;
        apply(value);
        notifyListeners();
      });
}

class AppModel extends _ModelBase with _Toasts, _FileBrowser, _Forge, _Find, _KeyNavigation, _WorkspaceChanges {
  AppModel(super.core, super.prefs)
      : laneColors = core.laneColors().map((rgb) => Color(0xFF000000 | rgb)).toList(),
        rowHeight = core.graphMetrics()[0],
        laneWidth = core.graphMetrics()[1] {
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

  /// The diff on screen, in `diffLayout` only (the core builds just that one).
  FfiDiff? diff;
  List<UnifiedRow> unifiedRows = const [];
  DecodedImages diffImages = const DecodedImages.empty();

  /// The layout `diff` was read in: until it is `diffLayout`, the diff is loading.
  DiffLayout? diffLayoutHeld;

  final List<Color> laneColors;
  final double rowHeight;
  final double laneWidth;

  // MARK: UI state

  SettingsTab settingsTab = SettingsTab.general;
  Sheet? sheet;
  Confirm? confirm;
  bool paletteOpen = false;
  /// The palette lists only repositories, of every workspace (⌘P).
  bool paletteRepositories = false;
  OverviewFilter overviewFilter = OverviewFilter.all;

  /// The view takes the graph's place, and its inspector's (files, pull requests, actions).
  bool get graphHidden => view == FfiView.files || view == FfiView.pullRequests || view == FfiView.actions;

  /// From the overview, the file browser, the pull requests or the actions to the graph's `v`.
  @override
  void _toGraph(FfiView v) {
    if (view == FfiView.overview || graphHidden) view = v;
    _syncFilesShown();
  }

  /// Reload the repository, and the pull requests or the actions while shown.
  void refresh() {
    send(const FfiCommand.refresh());
    if (view == FfiView.pullRequests) _refreshPulls();
    if (view == FfiView.actions) _refreshActions();
  }

  /// The summary of a loaded commit, if the graph has it.
  String? commitSummary(String oid) {
    for (final n in graph.nodes) {
      if (n.oid == oid) return n.summary;
    }
    return null;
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
  late final editorText = SyntaxController((text) => core.editSpans(text: text));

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
  final _graphLoad = Latest();
  final _diffLoad = Latest();
  String? _editPath;
  String? _diffPath;
  String? _conflictPath;
  String? _repoPath;

  /// The coalesced pull waiting for its slot (one per ~frame at most).
  Timer? _pullTimer;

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
    _stopTimers();
    _pullTimer?.cancel();
    prefs.removeListener(_prefsChanged);
    diffImages.evict();
    commitMessage.dispose();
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
  @override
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
    snap = core.snapshot();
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
        FfiCommand_CherryPickCommits() ||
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
  @override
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
    snap = core.snapshot();
    notifyListeners();
  }

  Future<String?> chooseFolder() => getDirectoryPath(confirmButtonText: tr('Choose'));

  Future<void> pickRepository() async {
    final path = await chooseFolder();
    if (path != null) open(path);
  }

  Future<void> scanFolder() async {
    final path = await chooseFolder();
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
  @override
  void select(FfiGraphNode node, {VoidCallback? andThen}) {
    send(node.isWip ? const FfiCommand.selectWorkingTree() : FfiCommand.selectCommit(oid: node.oid), andThen: () {
      diffFocus = false;
      keyPane = KeyPane.graph;
      fileSelection.clear();
      commitSelection.clear();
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
      FfiSelection_Commit(:final oid) => oid == wanted && commitDetails?.oid == wanted,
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

  @override
  void _openThenDo(String path, VoidCallback then) {
    if (isOpen(path)) {
      then();
      return;
    }
    _afterOpen = (path, then);
    open(path);
  }

  // MARK: Inspector tabs, repo status, diff navigation

  /// How many files changed (a partly staged file counts once).
  int get changeCount => changeItems().length;

  /// The changes in progress as one list, by path: each file once, with its
  /// staged and / or unstaged side.
  @override
  List<ChangeItem> changeItems() {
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
  @override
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
  @override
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
          for (final f in commitDetails?.files ?? const <FfiFileChange>[])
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
    } else if (commitSelection.isNotEmpty) {
      commitSelection.clear();
    } else if (view != FfiView.overview && snap.selection is! FfiSelection_None) {
      send(const FfiCommand.closeDrawer());
    }
    notifyListeners();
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

  /// The long lists, read at once when their revision moves (the rest of a pull uses them).
  late final List<Tracked> _reads = [
    Tracked((s) => s.refsRev, () => refs = core.refs()),
    Tracked((s) => s.statusRev, () => status = core.status()),
    Tracked((s) => s.detailsRev, () => commitDetails = core.commitDetails()),
    Tracked((s) => s.diffRev, () {
      conflict = core.conflict();
      _loadDiff();
    }),
  ];

  /// What loads in the background when its revision moves.
  late final List<Tracked> _loads = [
    Tracked((s) => s.graphRev, _loadGraph),
    Tracked((s) => s.filesRev, _loadFiles),
    Tracked((s) => s.fileRev, _loadOpenFile),
    Tracked((s) => s.changesRev, _loadChanges),
    Tracked((s) => s.pullsRev, _loadPulls),
    Tracked((s) => s.pullRev, _loadPullDetail),
    Tracked((s) => s.actionsRev, _loadActions),
    Tracked((s) => s.runRev, _loadRunDetail),
  ];

  /// Re-read the state and what moved; a revision already applied returns early, without notifying.
  void _pull({bool full = false}) {
    final next = core.snapshot();
    // Nothing moved since `snap` was read: keep it (and its identity).
    if (next.revision != snap.revision) snap = next;
    if (!full && snap.revision == _pulledRev) return;
    _pulledRev = snap.revision;
    for (final list in _reads) {
      list.sync(snap, force: full);
    }
    if (!identical(status, _itemsOf)) _followChanges();
    // A command waiting for its repository (`openThen`): send it once that
    // repository is open; drop it if a different one opened.
    final pending = _afterOpen;
    if (pending != null && snap.repo != null && snap.repo!.path != _repoPath) {
      _afterOpen = null;
      if (isOpen(pending.$1)) pending.$2();
    }
    // A conflict to resolve pushes the diff column; a diff that went away pops it.
    if (conflict?.path != _conflictPath) {
      _conflictPath = conflict?.path;
      if (_conflictPath != null) diffFocus = true;
    }
    if (snap.repo == null || (snap.diffRequest == null && conflict == null)) diffFocus = false;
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
    for (final load in _loads) {
      load.sync(snap, force: full);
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
      editorText.open(base);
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
  Future<void> _loadGraph() => _load(_graphLoad, () => core.graphSince(knownRev: _graphHeld), (FfiGraphPage page) {
        final start = page.start;
        if (start > graph.nodes.length) {
          // Shouldn't happen (the core only keeps rows we hold); re-read it all.
          _graphHeld = BigInt.zero;
          _loadGraph();
          return;
        }
        graph = CommitGraph(
          nodes: start == 0 ? page.nodes : [...graph.nodes.take(start), ...page.nodes],
          authors: page.authors,
          laneCount: page.laneCount,
          hasMore: page.hasMore,
        );
        _graphHeld = page.rev;
        // Only the tiles the new rows reach are laid out again.
        graphLayout = start == 0 ? GraphLayout(graph) : GraphLayout.extend(graphLayout, graph, start);
        graphVersion++;
        // Selected commits a rewrite replaced are dropped.
        if (commitSelection.isNotEmpty) {
          final shown = {for (final n in graph.nodes) n.oid};
          commitSelection.retainWhere(shown.contains);
        }
      });

  Future<void> _loadDiff() {
    final layout = _diffLayoutRead = diffLayout;
    return _load(_diffLoad, () => core.diff(layout: layout.ffi), (FfiDiff? d) {
      diff = d;
      diffLayoutHeld = layout;
      unifiedRows = d == null ? const [] : UnifiedRow.flatten(d);
      diffImages = diffImages.next(d?.image);
    });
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
        commitSelection.clear();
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

  void focusChanged(bool focused) {
    core.send(command: FfiCommand.windowFocused(focused: focused));
    // Periodic refreshes wait for the window: regaining the focus reloads anyway.
    focused ? _startTimers() : _stopTimers();
  }

  final List<Timer> _timers = [];
  Timer? _summaryTimer;

  void _startTimers() {
    if (_disposed || _timers.isNotEmpty) return;
    // Without a filesystem watcher, poll the working tree while focused.
    _timers.add(Timer.periodic(const Duration(seconds: 2), (_) {
      if (!snap.watcherOk && snap.windowFocused && snap.repo != null && view != FfiView.overview) {
        core.send(command: const FfiCommand.pollWorkingTree());
      }
    }));
    // Follow the runs while one is running or was just started.
    _timers.add(Timer.periodic(const Duration(seconds: 10), (_) {
      if (view == FfiView.actions && snap.windowFocused && snap.actions?.loading == false && _runsMoving) {
        _refreshActions(workflows: false);
      }
    }));
    _restartSummaryTimer();
  }

  void _stopTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _summaryTimer?.cancel();
    _summaryTimer = null;
  }

  /// Keep the overview fresh while shown; more often for the side-by-side changes (only the open repo is watched).
  @override
  void _restartSummaryTimer() {
    _summaryTimer?.cancel();
    _summaryTimer = null;
    if (_disposed || _timers.isEmpty) return;
    _summaryTimer = Timer.periodic(Duration(seconds: _changesShown ? 15 : 60), (_) {
      if (view == FfiView.overview && snap.windowFocused) core.send(command: const FfiCommand.refreshSummaries());
    });
  }
}

/// `path` without its trailing separator, and where its last component starts.
(String, int) _lastCut(String path) {
  final trimmed = AppModel._trimmed(path);
  return (trimmed, trimmed.lastIndexOf(RegExp(r'[/\\]')));
}

/// The last component of a file path (`/a/b/` → `b`).
String lastPathComponent(String path) {
  final (trimmed, cut) = _lastCut(path);
  return cut < 0 ? trimmed : trimmed.substring(cut + 1);
}

/// The folder holding `path`, with its separator (`/a/b/` → `/a/`), so a root (`/`, `C:\`) stays one.
String parentPath(String path) {
  final (trimmed, cut) = _lastCut(path);
  return cut < 0 ? trimmed : trimmed.substring(0, cut + 1);
}
