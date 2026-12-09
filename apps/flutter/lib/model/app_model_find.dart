part of 'app_model.dart';

/// Find in the graph (⌘F): the loaded commits matching a query, stepped through.
mixin _Find on _ModelBase {
  /// The graph view instead of the overview or a pane (`AppModel`).
  void _toGraph(FfiView v);
  void focusLists();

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

  @override
  void dispose() {
    findQuery.dispose();
    findFocus.dispose();
    super.dispose();
  }
}
