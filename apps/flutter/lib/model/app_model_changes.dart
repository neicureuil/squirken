part of 'app_model.dart';

/// The key of `f` of `repo` in `expandedChanges`.
String changedFileKey(String repo, FfiChangedFile f) => '$repo\n${f.staged ? 's' : 'u'}\n${f.path}';

/// The overview's Changes mode: every workspace repository's changes in progress, side by side.
mixin _WorkspaceChanges on _ModelBase {
  void _openThenDo(String path, VoidCallback then);
  void openFile(FfiDiffRequest request);

  /// The refresh period of the summaries changed with the mode (`AppModel`).
  void _restartSummaryTimer();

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

  /// The `changesRev` `workspaceChanges` was read at.
  BigInt _changesHeld = BigInt.zero;

  /// The changes of the repository at `path`, if listed.
  FfiRepoChanges? changesOf(String path) {
    for (final r in workspaceChanges) {
      if (r.path == path) return r;
    }
    return null;
  }

  /// Files of the side-by-side changes whose patch is unfolded (`changedFileKey`).
  final Set<String> expandedChanges = {};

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
  final _changesLoad = Latest();

  /// Tell the core whether the side-by-side changes are on screen. Returns
  /// true when it just started showing them (which refreshes everything).
  bool _syncChangesShown() {
    final want = view == FfiView.overview && _overviewMode == OverviewMode.changes;
    if (want == _changesShown) return false;
    _changesShown = want;
    core.send(command: FfiCommand.showWorkspaceChanges(shown: want));
    if (!want) _dropChanges();
    _restartSummaryTimer();
    return want;
  }

  void _dropChanges() {
    _changesLoad.cancel();
    workspaceChanges = const [];
    _changesHeld = BigInt.zero;
  }

  Future<void> _loadChanges() {
    if (!_changesShown) {
      _dropChanges();
      return Future.value();
    }
    return _load(_changesLoad, () => core.workspaceChangesSince(knownRev: _changesHeld), (FfiChangesUpdate u) {
      workspaceChanges = u.full ? u.repos : _mergeChanges(workspaceChanges, u.repos);
      _changesHeld = u.rev;
    });
  }

  /// `held` with `changed` swapped in by path (new ones last): the others keep their instance, so their column doesn't rebuild.
  static List<FfiRepoChanges> _mergeChanges(List<FfiRepoChanges> held, List<FfiRepoChanges> changed) {
    final byPath = {for (final r in changed) r.path: r};
    return [for (final r in held) byPath.remove(r.path) ?? r, ...byPath.values];
  }

  /// Open `repo` on its changes with `request`'s diff in the center column.
  void openChangedFile(String repo, FfiChangedFile f) {
    final request = f.staged ? FfiDiffRequest.staged(path: f.path) : FfiDiffRequest.unstaged(path: f.path);
    _openThenDo(repo, () => send(const FfiCommand.selectWorkingTree(), andThen: () => openFile(request)));
  }
}
