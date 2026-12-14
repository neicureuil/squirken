part of 'app_model.dart';

/// The keys that drive the lists (the graph, the inspector's files) and the files picked together.
mixin _KeyNavigation on _ModelBase {
  List<ChangeItem> changeItems();
  List<FfiDiffRequest> shownChanges();
  void select(FfiGraphNode node, {VoidCallback? andThen});
  void showDiff(FfiDiffRequest request);
  void showChangesTab({VoidCallback? andThen});
  void _toGraph(FfiView v);

  /// Toggled folders as `<list>:<path>`: folded in the inspector (`staged:`, `unstaged:`, `commit:`), unfolded in `files:`.
  final Set<String> collapsedFileFolders = {};

  void toggleFileFolder(String key) {
    if (!collapsedFileFolders.remove(key)) collapsedFileFolders.add(key);
    _foldersRev++;
    notifyListeners();
  }

  /// The changes' sections the user folded (`stagedListKey` / `unstagedListKey`): their rows are hidden, from the keys too.
  final Set<String> foldedChangeSections = {};

  void toggleChangeSection(String listKey) {
    if (!foldedChangeSections.remove(listKey)) foldedChangeSections.add(listKey);
    _foldersRev++;
    notifyListeners();
  }

  /// Bumped when `collapsedFileFolders` or `foldedChangeSections` change (caches key on it).
  int _foldersRev = 0;
  int get foldersRev => _foldersRev;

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
      selection is FfiSelection_Commit ? commitDetails : status,
      prefs.fileTree,
      foldersRev,
    );
    final cached = _shownFilesCache;
    if (cached != null && cached.$1 == key) return cached.$2;
    final files = switch (selection) {
      FfiSelection_WorkingTree() || FfiSelection_None() => shownChanges(),
      FfiSelection_Commit(:final oid) => [
          for (final f in _shownOrder(commitDetails?.files ?? const <FfiFileChange>[], (f) => f.path, 'commit'))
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
      status.unstaged.any((e) => e.path == path && e.change == FfiChangeKind.conflicted);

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
        ..addAll(from < 0 || to < 0 ? [request] : _span(files, from, to));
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

  // MARK: Selecting several commits (⇧-click, ⌘-click), to squash or cherry-pick them together

  /// The commits selected together in the graph: their menu acts on all of them.
  final Set<String> commitSelection = {};

  bool isCommitSelected(String oid) => commitSelection.contains(oid);

  /// A graph row click: plain selects it; ⇧ ranges from the selected commit, ⌘ (Ctrl off macOS) toggles it.
  void commitClicked(FfiGraphNode node) {
    final keys = HardwareKeyboard.instance;
    final anchor = switch (snap.selection) {
      FfiSelection_Commit(:final oid) => oid,
      _ => null,
    };
    final rows = graph.nodes;
    final from = rows.indexWhere((n) => n.oid == anchor);
    final ranging = keys.isShiftPressed && from >= 0;
    final toggling = !keys.isShiftPressed && (keys.isMetaPressed || keys.isControlPressed);
    if (node.isWip || anchor == null || !(ranging || toggling)) return select(node);
    if (ranging) {
      final to = rows.indexWhere((n) => n.oid == node.oid);
      commitSelection
        ..clear()
        ..addAll(_span(rows, from, to).where((n) => !n.isWip).map((n) => n.oid));
    } else {
      // The commit the inspector shows is the first one picked, and stays picked.
      if (commitSelection.isEmpty) commitSelection.add(anchor);
      if (node.oid != anchor && !commitSelection.remove(node.oid)) commitSelection.add(node.oid);
    }
    keyPane = KeyPane.graph;
    focusLists();
    notifyListeners();
  }

  /// What an action on commit `oid` applies to: the selected commits when it is one of several (in graph order), else just it.
  List<String> commitsActingOn(String oid) {
    if (commitSelection.length < 2 || !commitSelection.contains(oid)) return [oid];
    return [
      for (final n in graph.nodes)
        if (commitSelection.contains(n.oid)) n.oid,
    ];
  }

  void clearCommitSelection() {
    if (commitSelection.isEmpty) return;
    commitSelection.clear();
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

  @override
  void dispose() {
    keyFocus.dispose();
    composerFocus.dispose();
    super.dispose();
  }
}

/// The items of `xs` from index `a` to index `b`, both included, in either order.
List<T> _span<T>(List<T> xs, int a, int b) => a < b ? xs.sublist(a, b + 1) : xs.sublist(b, a + 1);
