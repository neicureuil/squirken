import 'package:flutter_test/flutter_test.dart';
import 'package:squirken/bridge.dart';
import 'package:squirken/ui/graph/graph_layout.dart';

FfiGraphNode node(int row, {int col = 0, List<FfiParentLink> parents = const [], bool wip = false, bool merge = false}) =>
    FfiGraphNode(
      oid: 'c${row.toString().padLeft(9, '0')}',
      summary: 's$row',
      author: 0,
      time: 0,
      column: col,
      row: row,
      parents: parents,
      refs: const [],
      isMerge: merge,
      isWip: wip,
    );

/// A link to the parent at `row` (`null`: beyond the loaded page).
FfiParentLink link(int? row, {int from = 0, int to = 0, int color = 0}) =>
    FfiParentLink(row: row, fromCol: from, toCol: to, color: color);

CommitGraph graphOf(List<FfiGraphNode> nodes, {int lanes = 1, bool more = false}) => CommitGraph(
      nodes: nodes,
      authors: const [FfiAuthor(name: 'Ada Lovelace', email: 'ada@x')],
      laneCount: lanes,
      hasMore: more,
    );

void main() {
  mainIncremental();

  test('a linear history fills one tile with edges and dots', () {
    final layout = GraphLayout(graphOf([
      node(0, parents: [link(1)], wip: true),
      node(1, parents: [link(2)]),
      node(2),
    ]));
    expect(layout.rowCount, 3);
    expect(layout.tiles, hasLength(1));
    expect(layout.rowsInTile(0), 3);
    expect(layout.tiles[0].edges, hasLength(2));
    expect(layout.tiles[0].edges.first.wip, isTrue);
    expect(layout.tiles[0].edges.first.toRow, 1);
    expect(layout.tiles[0].dots.map((d) => d.kind), [DotKind.wip, DotKind.commit, DotKind.commit]);
  });

  test('an edge crossing a tile boundary lands in every tile it spans', () {
    final n = GraphLayout.tileRows * 2 + 5;
    final nodes = [
      node(0, parents: [link(n - 1, to: 1, color: 3)], merge: true),
      for (var r = 1; r < n; r++) node(r),
    ];
    final layout = GraphLayout(graphOf(nodes, lanes: 2));
    expect(layout.tiles, hasLength(3));
    expect(layout.rowsInTile(2), 5);
    for (final tile in layout.tiles) {
      expect(tile.edges.where((e) => e.color == 3), hasLength(1));
    }
    expect(layout.tiles[0].dots.first.kind, DotKind.merge);
  });

  test('a parent beyond the loaded page points at the bottom edge', () {
    final layout = GraphLayout(graphOf([node(0, parents: [link(null)])], more: true));
    expect(layout.tiles[0].edges.single.toRow, 0.5);
  });

  test('short SHA and author are derived from the lean node', () {
    final g = graphOf([node(4)]);
    expect(g.nodes.single.shortOid, 'c000000');
    expect(g.authorOf(g.nodes.single).name, 'Ada Lovelace');
    // An index outside the table (shouldn't happen) degrades to blank.
    final stray = FfiGraphNode(
      oid: 'x', summary: '', author: 9, time: 0, column: 0, row: 0,
      parents: const [], refs: const [], isMerge: false, isWip: false,
    );
    expect(g.authorOf(stray).name, '');
    expect(stray.shortOid, 'x');
  });
}

/// Every tile's edges and dots, as text (to compare two layouts).
List<String> describe(GraphLayout l) => [
      for (var t = 0; t < l.tiles.length; t++) 'tile $t: ${l.tiles[t].edges} ${l.tiles[t].dots}',
    ];

/// A two-lane history `n` rows deep with merges and long edges; parents past
/// `loaded` are beyond the page.
List<FfiGraphNode> history(int n, int loaded) {
  int? at(int r) => r < loaded ? r : null;
  return [
    for (var r = 0; r < loaded; r++)
      node(r,
          col: r % 3 == 0 ? 1 : 0,
          merge: r % 10 == 0,
          parents: [
            if (r + 1 < n) link(at(r + 1), from: r % 3 == 0 ? 1 : 0, color: r % 4),
            // A long side edge every so often (crossing tiles).
            if (r % 10 == 0 && r + 90 < n) link(at(r + 90), from: 0, to: 1, color: 7),
          ]),
  ];
}

void incrementalMatchesFull(int n, int first, int second) {
  final page1 = graphOf(history(n, first), more: true);
  final page2 = graphOf(history(n, second));
  // The core re-sends the rows from the first one that changed: the last
  // rows of page 1 (their parents are now loaded).
  var start = 0;
  while (start < first && start < second) {
    final a = page1.nodes[start].parents.map((p) => p.row).toList();
    final b = page2.nodes[start].parents.map((p) => p.row).toList();
    if (a.toString() != b.toString()) break;
    start++;
  }
  final full = GraphLayout(page2);
  final extended = GraphLayout.extend(GraphLayout(page1), page2, start);
  expect(extended.rowCount, full.rowCount);
  expect(describe(extended), describe(full));
}

void mainIncremental() {
  test('extending a layout with a new page matches a full build', () {
    incrementalMatchesFull(400, 100, 260);
    incrementalMatchesFull(400, 128, 400);
    incrementalMatchesFull(400, 64, 70);
    incrementalMatchesFull(300, 200, 300);
  });

  test('extending keeps the tiles above the first changed one', () {
    // A linear page of 150 rows whose last row's parent is beyond it; the
    // next page re-sends that row (its parent is now row 150).
    List<FfiGraphNode> linear(int loaded, int n) => [
          for (var r = 0; r < loaded; r++) node(r, parents: [if (r + 1 < n) link(r + 1 < loaded ? r + 1 : null)]),
        ];
    final before = GraphLayout(graphOf(linear(150, 300), more: true));
    final page = graphOf(linear(300, 300));
    final after = GraphLayout.extend(before, page, 149);
    expect(identical(after.tiles[0], before.tiles[0]), isTrue);
    expect(identical(after.tiles[1], before.tiles[1]), isTrue);
    expect(describe(after), describe(GraphLayout(page)));
  });
}
