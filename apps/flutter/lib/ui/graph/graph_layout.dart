/// The graph's lanes and dots, bucketed per tile of `tileRows` rows — built
/// once per `graph_rev`. Each tile is painted
/// by its own `CustomPainter`, so the log is never one canvas as tall as the
/// history.
library;

import '../../bridge.dart';

class GraphEdge {
  const GraphEdge({
    required this.fromRow,
    required this.toRow,
    required this.fromCol,
    required this.toCol,
    required this.color,
    required this.wip,
    this.offPage = false,
  });

  final double fromRow;

  /// Fractional for a parent beyond the loaded page: the log's bottom edge.
  final double toRow;
  final int fromCol;
  final int toCol;
  final int color;
  final bool wip;

  /// The parent is beyond the loaded page (the edge runs off the bottom).
  final bool offPage;

  @override
  String toString() => 'GraphEdge($fromRow→$toRow, $fromCol→$toCol, c$color${wip ? ', wip' : ''}${offPage ? ', off' : ''})';
}

enum DotKind { commit, merge, wip }

class GraphDot {
  const GraphDot({required this.row, required this.col, required this.color, required this.kind, this.head = false});
  final int row;
  final int col;
  final int color;
  final DotKind kind;

  /// The checked-out commit (HEAD points at it): drawn with a halo.
  final bool head;

  @override
  String toString() => 'GraphDot($row, $col, c$color, ${kind.name})';
}

class GraphTile {
  final List<GraphEdge> edges = [];
  final List<GraphDot> dots = [];
}

class GraphLayout {
  GraphLayout.empty()
      : rowCount = 0,
        tiles = const [],
        _firstOffPageRow = null;

  factory GraphLayout(CommitGraph graph) {
    final n = graph.nodes.length;
    final tiles = List.generate((n + tileRows - 1) ~/ tileRows, (_) => GraphTile());
    int? offPage;
    for (final node in graph.nodes) {
      offPage = _addNode(tiles, node, n, offPage);
    }
    return GraphLayout._(n, tiles, offPage);
  }

  /// `graph` laid out from `previous`, the layout of the same graph whose
  /// rows from `start` on were replaced (a "load more" page): the tiles
  /// above the first one the change reaches are kept as they are. That is
  /// the tile of `start`, or an earlier one holding an edge that ran off the
  /// old page's bottom (its end moves with the bottom, or meets its parent
  /// now loaded).
  factory GraphLayout.extend(GraphLayout previous, CommitGraph graph, int start) {
    if (start <= 0 || start > previous.rowCount) return GraphLayout(graph);
    final n = graph.nodes.length;
    final offRow = previous._firstOffPageRow;
    final from = offRow != null && offRow < start ? offRow : start;
    final keep = from ~/ tileRows;
    final count = (n + tileRows - 1) ~/ tileRows;
    final tiles = <GraphTile>[
      for (var t = 0; t < keep && t < count; t++) previous.tiles[t],
      for (var t = keep; t < count; t++) GraphTile(),
    ];
    // Edges from the kept rows that cross into the rebuilt tiles: all of
    // them pass through the first rebuilt tile.
    final firstRow = keep * tileRows;
    if (keep < previous.tiles.length) {
      for (final e in previous.tiles[keep].edges) {
        if (e.fromRow < firstRow && !e.offPage) _addEdge(tiles, e, fromTile: keep);
      }
    }
    int? offPage;
    for (var r = firstRow; r < n; r++) {
      offPage = _addNode(tiles, graph.nodes[r], n, offPage);
    }
    return GraphLayout._(n, tiles, offPage);
  }

  GraphLayout._(this.rowCount, this.tiles, this._firstOffPageRow);

  /// Lay out `node`'s edges and dot; returns the first row with an edge
  /// running off the page (`offPage` or this node's row).
  static int? _addNode(List<GraphTile> tiles, FfiGraphNode node, int n, int? offPage) {
    final from = node.row.toDouble();
    for (final link in node.parents) {
      // A parent beyond the loaded page: the edge runs off the bottom.
      final off = link.row == null;
      if (off) offPage ??= node.row;
      _addEdge(
        tiles,
        GraphEdge(
          fromRow: from,
          toRow: link.row?.toDouble() ?? n - 0.5,
          fromCol: link.fromCol,
          toCol: link.toCol,
          color: link.color,
          wip: node.isWip,
          offPage: off,
        ),
      );
    }
    final kind = node.isWip
        ? DotKind.wip
        : node.isMerge
            ? DotKind.merge
            : DotKind.commit;
    tiles[node.row ~/ tileRows].dots.add(GraphDot(
          row: node.row,
          col: node.column,
          color: node.parents.isNotEmpty ? node.parents.first.color : node.column,
          kind: kind,
          head: node.refs.any((r) => r.kind == FfiRefKind.head),
        ));
    return offPage;
  }

  /// Add `e` to every tile it spans (from `fromTile` on: the tiles above
  /// are kept ones that already have it).
  static void _addEdge(List<GraphTile> tiles, GraphEdge e, {int fromTile = 0}) {
    final from = e.fromRow, to = e.toRow;
    final span = (from < to ? from : to).toInt() ~/ tileRows;
    final lo = span < fromTile ? fromTile : span;
    final hi = ((((from > to ? from : to) + 0.5).toInt()) ~/ tileRows).clamp(0, tiles.length - 1);
    for (var t = lo; t <= hi; t++) {
      tiles[t].edges.add(e);
    }
  }

  static const tileRows = 64;

  final int rowCount;
  final List<GraphTile> tiles;

  /// The first row with an edge running off the bottom (null: none).
  final int? _firstOffPageRow;

  /// Rows in tile `t` (the last one may be short).
  int rowsInTile(int t) {
    final left = rowCount - t * tileRows;
    return left < tileRows ? left : tileRows;
  }
}

/// The abbreviated SHA (the first 7 characters, as git shows them).
String shortSha(String oid) => oid.length > 7 ? oid.substring(0, 7) : oid;

/// What the core no longer sends per node (it would be copied for every
/// commit): derived on demand.
extension GraphNodeDerived on FfiGraphNode {
  String get shortOid => shortSha(oid);
}

/// The graph rows loaded so far: the pages `graphSince` sent, joined.
class CommitGraph {
  const CommitGraph({required this.nodes, required this.authors, required this.laneCount, required this.hasMore});

  static const empty = CommitGraph(nodes: [], authors: [], laneCount: 0, hasMore: false);

  final List<FfiGraphNode> nodes;
  final List<FfiAuthor> authors;
  final int laneCount;
  final bool hasMore;

  /// The author of `node`, from the graph's shared table.
  FfiAuthor authorOf(FfiGraphNode node) =>
      node.author < authors.length ? authors[node.author] : const FfiAuthor(name: '', email: '');
}
