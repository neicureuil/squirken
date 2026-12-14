/// The commit log. The lanes and dots are drawn
/// from the core's lane layout (`GraphLayout`) by one `CustomPainter` per tile
/// of `GraphLayout.tileRows` rows, laid out lazily so only the visible tiles
/// exist (one canvas as tall as the whole log would cost a backing store per
/// pixel of history); each tile's text rows sit under its painter, with
/// selection, hover and the commit context menu.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../bridge.dart';
import '../../l10n/l10n.dart';
import '../../model/app_model.dart';
import '../../model/prefs.dart';
import '../../model/scope.dart';
import '../../theme.dart';
import '../file_row.dart';
import '../menus.dart';
import '../pressable.dart';
import 'graph_layout.dart';

const double _pad = 12;
const double _maxGraphWidth = 260;
/// The author: an avatar and the first name (the tooltip has the full name
/// and email).
const double _authorWidth = 104;
const double _whenWidth = 96;
const double _shaWidth = 70;

/// The narrowest the commit message column gets before optional columns
/// make way.
const double _minMessageWidth = 260;

/// The tightest lane spacing (a dot is 9 px wide); more lanes are clipped.
const double _minLaneSpacing = 9;
const double _footerHeight = 44;

class GraphView extends StatefulWidget {
  const GraphView({super.key});

  @override
  State<GraphView> createState() => _GraphViewState();
}

class _GraphViewState extends State<GraphView> {
  final _scroll = ScrollController();

  /// The graph version a "load more" was last sent for (once per page).
  int? _loadMoreSentFor;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    // The graph's geometry, the visible columns and a pending scroll: not
    // the selection or the find state (the rows follow those themselves).
    final (_, dividers, _, scrollTarget, scrollToTop) = AppScope.select(
      context,
      (m) => (
        m.graphVersion,
        m.prefs.graphSeparators,
        [for (final c in GraphColumn.values) m.prefs.showsColumn(c)],
        m.scrollTarget,
        m.scrollToTop,
      ),
    );
    final scrollPending = scrollTarget != null || scrollToTop;
    final graph = model.graph;
    final layout = model.graphLayout;
    final lanes = math.max(graph.laneCount, 1).toDouble();
    final tileCount = layout.tiles.length;

    if (scrollPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTarget(model));
    }

    return LayoutBuilder(builder: (context, box) {
      // The graph column: as wide as its lanes (at least the "Graph" label),
      // but never more than ~30% of the view, so the messages keep room.
      final cap = math.min(_maxGraphWidth, math.max(120.0, box.maxWidth * 0.3));
      final graphWidth = math.min(math.max(_pad * 2 + lanes * model.laneWidth, 64.0), cap);
      // Many lanes squeeze together, but not below a readable spacing — the
      // lanes past the column's edge are clipped instead.
      final spacing = math.max(_minLaneSpacing, math.min(model.laneWidth, (graphWidth - _pad * 2) / lanes));
      final columns = _fittingColumns(model.prefs, box.maxWidth - graphWidth, dividers);
      return _build(model, layout, graph, graphWidth, spacing, dividers, columns, tileCount);
    });
  }

  /// The optional columns the prefs show that fit beside a message column of
  /// at least `_minMessageWidth`: when the view is too narrow they drop from
  /// the right (SHA, then date, then author) rather than squash the messages.
  static List<GraphColumn> _fittingColumns(UiPrefs prefs, double room, bool dividers) {
    final shown = [for (final c in GraphColumn.values) if (prefs.showsColumn(c)) c];
    double width(List<GraphColumn> cs) => cs.fold(0.0, (sum, c) => sum + _columnWidth(c) + (dividers ? 1 : 0));
    while (shown.isNotEmpty && room - width(shown) < _minMessageWidth) {
      shown.removeLast();
    }
    return shown;
  }

  Widget _build(AppModel model, GraphLayout layout, CommitGraph graph, double graphWidth, double spacing, bool dividers,
      List<GraphColumn> columns, int tileCount) {
    final rowH = model.rowHeight;
    // No column header: the columns speak for themselves (which optional
    // ones show is a Settings choice).
    return ListView.builder(
      controller: _scroll,
      itemCount: tileCount + (graph.hasMore ? 1 : 0),
      itemExtentBuilder: (i, _) {
        if (i < tileCount) return layout.rowsInTile(i) * rowH;
        if (i == tileCount && graph.hasMore) return _footerHeight;
        return null;
      },
      itemBuilder: (context, t) {
        if (t >= tileCount) return _loadMore(model);
        return _GraphTileView(
          tileIndex: t,
          graphWidth: graphWidth,
          spacing: spacing,
          dividers: dividers,
          columns: columns,
        );
      },
    );
  }

  /// The footer: a "Load more" link, and the next page fetched as soon as
  /// it scrolls into reach.
  Widget _loadMore(AppModel model) {
    if (_loadMoreSentFor != model.graphVersion) {
      _loadMoreSentFor = model.graphVersion;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && model.graph.hasMore) model.send(const FfiCommand.loadMore());
      });
    }
    return Center(
      child: _LinkButton(
        label: tr('Load more commits'),
        onTap: () => model.send(const FfiCommand.loadMore()),
      ),
    );
  }

  /// Bring `model.scrollTarget` to the middle of the viewport (or go back
  /// to the top for `scrollToTop`), then consume it.
  void _scrollToTarget(AppModel model) {
    if (!mounted) return;
    if (model.scrollToTop) {
      model.scrollToTop = false;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
    final target = model.scrollTarget;
    if (target == null) return;
    final nearest = model.scrollNearest;
    model.scrollTarget = null;
    model.scrollNearest = false;
    if (!_scroll.hasClients) return;
    final index = model.graph.nodes.indexWhere((n) => n.oid == target);
    if (index < 0) return;
    final position = _scroll.position;
    final rowH = model.rowHeight;
    if (nearest) {
      // A key step: move just enough to show the row (plus one row of
      // context), without animating — the key may be repeating.
      final top = index * rowH - rowH;
      final bottom = (index + 2) * rowH;
      if (top < position.pixels) {
        _scroll.jumpTo(top.clamp(position.minScrollExtent, position.maxScrollExtent));
      } else if (bottom > position.pixels + position.viewportDimension) {
        _scroll.jumpTo(
            (bottom - position.viewportDimension).clamp(position.minScrollExtent, position.maxScrollExtent));
      }
      return;
    }
    final offset = (index * rowH + rowH / 2 - position.viewportDimension / 2)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    _scroll.animateTo(offset, duration: const Duration(milliseconds: 250), curve: Curves.easeInOut);
  }
}

/// The width of an optional graph column.
double _columnWidth(GraphColumn c) => switch (c) {
      GraphColumn.author => _authorWidth,
      GraphColumn.date => _whenWidth,
      GraphColumn.sha => _shaWidth,
    };

/// One tile: its rows, with the tile's lanes painted over them (the painter
/// ignores the pointer, so rows keep their hover and clicks).
class _GraphTileView extends StatelessWidget {
  const _GraphTileView({
    required this.tileIndex,
    required this.graphWidth,
    required this.spacing,
    required this.dividers,
    required this.columns,
  });

  final int tileIndex;
  final double graphWidth;
  final double spacing;
  final bool dividers;
  final List<GraphColumn> columns;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    AppScope.select(context, (m) => m.graphVersion);
    final layout = model.graphLayout;
    final rowH = model.rowHeight;
    final first = tileIndex * GraphLayout.tileRows;
    final count = layout.rowsInTile(tileIndex);
    final nodes = model.graph.nodes;
    return Stack(children: [
      Column(children: [
        for (var r = first; r < first + count && r < nodes.length; r++)
          SizedBox(
            height: rowH,
            child: GraphRow(
              key: ValueKey(nodes[r].oid),
              node: nodes[r],
              graphWidth: graphWidth,
              dividers: dividers,
              columns: columns,
            ),
          ),
      ]),
      Positioned(
        left: 0,
        top: 0,
        width: graphWidth,
        height: count * rowH,
        child: IgnorePointer(
          child: ClipRect(
            child: CustomPaint(
              painter: _TilePainter(
                tile: layout.tiles[tileIndex],
                tileIndex: tileIndex,
                version: model.graphVersion,
                rowHeight: rowH,
                spacing: spacing,
                colors: model.laneColors,
                background: Theme.of(context).colorScheme.surface,
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Paints one tile: the edges crossing it (clipped to its frame) and its
/// dots, in log coordinates shifted up to the tile's first row.
class _TilePainter extends CustomPainter {
  _TilePainter({
    required this.tile,
    required this.tileIndex,
    required this.version,
    required this.rowHeight,
    required this.spacing,
    required this.colors,
    required this.background,
  });

  final GraphTile tile;
  final int tileIndex;
  final int version;
  final double rowHeight;
  final double spacing;
  final List<Color> colors;

  /// Fills the hole of a commit ring.
  final Color background;

  double _x(int column) => _pad + column * spacing + spacing / 2;

  /// A row's center; fractional rows place the off-page end of an edge.
  double _y(double row) => row * rowHeight + rowHeight / 2;

  Color _color(int lane) => colors[lane % colors.length];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(0, -tileIndex * GraphLayout.tileRows * rowHeight);

    // Edges first, so dots sit on top. The WIP row's edge is dashed.
    for (final e in tile.edges) {
      final from = Offset(_x(e.fromCol), _y(e.fromRow));
      final to = Offset(_x(e.toCol), _y(e.toRow));
      final path = _edge(from, to);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..color = _color(e.color);
      if (e.wip) {
        paint.strokeWidth = 1.5;
        canvas.drawPath(_dashed(path, const [3, 3]), paint);
      } else {
        paint
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, paint);
      }
    }

    const r = 4.5;
    final halo = Paint()..color = background;
    for (final d in tile.dots) {
      final c = Offset(_x(d.col), _y(d.row.toDouble()));
      final lane = _color(d.color);
      switch (d.kind) {
        case DotKind.wip:
          final ring = Path()..addOval(Rect.fromCircle(center: c, radius: r));
          canvas.drawCircle(c, r, halo);
          canvas.drawPath(
            _dashed(ring, const [2, 2]),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = lane,
          );
        case DotKind.merge || DotKind.commit:
          // Solid dots cut out of the lanes by a ring of the background;
          // merges (where lanes meet, saying nothing new) are smaller, the
          // checked-out commit larger, with a soft halo.
          final radius = d.head ? r + 1 : (d.kind == DotKind.merge ? r - 1 : r);
          canvas.drawCircle(c, radius + 2, halo);
          canvas.drawCircle(c, radius, Paint()..color = lane);
          if (d.head) {
            canvas.drawCircle(
              c,
              radius + 3.5,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = lane.withValues(alpha: 0.35),
            );
          }
      }
    }
    canvas.restore();
  }

  /// A straight line within a lane; a branch-out curves over the first row
  /// (then runs straight), a merge-back runs straight then curves over the
  /// last row.
  Path _edge(Offset from, Offset to) {
    final p = Path()..moveTo(from.dx, from.dy);
    if ((from.dx - to.dx).abs() < 0.5) {
      p.lineTo(to.dx, to.dy);
    } else if (to.dx > from.dx) {
      final ey = math.min(from.dy + rowHeight, to.dy);
      final cy = (from.dy + ey) / 2;
      p.cubicTo(from.dx, cy, to.dx, cy, to.dx, ey);
      p.lineTo(to.dx, to.dy);
    } else {
      final sy = math.max(to.dy - rowHeight, from.dy);
      p.lineTo(from.dx, sy);
      final cy = (sy + to.dy) / 2;
      p.cubicTo(from.dx, cy, to.dx, cy, to.dx, to.dy);
    }
    return p;
  }

  /// `source` cut into dashes of `pattern` (on, off, …) lengths.
  static Path _dashed(Path source, List<double> pattern) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      var d = 0.0;
      var i = 0;
      while (d < metric.length) {
        final len = pattern[i % pattern.length];
        if (i.isEven) out.addPath(metric.extractPath(d, d + len), Offset.zero);
        d += len;
        i++;
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(_TilePainter old) =>
      old.version != version ||
      old.tileIndex != tileIndex ||
      old.tile != tile ||
      old.rowHeight != rowHeight ||
      old.spacing != spacing ||
      old.colors != colors ||
      old.background != background;
}

/// One commit (or the WIP row): message with its ref pills, author, date, SHA.
class GraphRow extends StatefulWidget {
  const GraphRow({
    super.key,
    required this.node,
    required this.graphWidth,
    required this.dividers,
    this.columns = GraphColumn.values,
  });

  final FfiGraphNode node;
  final double graphWidth;
  final bool dividers;

  /// The optional columns shown, as the header lays them out.
  final List<GraphColumn> columns;

  @override
  State<GraphRow> createState() => _GraphRowState();
}

class _GraphRowState extends State<GraphRow> {
  bool _hovered = false;
  DateTime? _lastTap;

  /// A click selects the row at once; a second one right after opens its
  /// first file (like Return).
  void _tap() {
    final model = AppScope.read(context);
    final keys = HardwareKeyboard.instance;
    // ⇧- and ⌘-clicks select commits: two in a row are no double click.
    if (keys.isShiftPressed || keys.isMetaPressed || keys.isControlPressed) {
      _lastTap = null;
      return model.commitClicked(widget.node);
    }
    final now = DateTime.now();
    final last = _lastTap;
    if (last != null && now.difference(last) < const Duration(milliseconds: 350)) {
      _lastTap = null;
      model.openFirstFile(widget.node);
      return;
    }
    _lastTap = now;
    model.commitClicked(widget.node);
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final node = widget.node;
    // A row rebuilds when its own selection or find dimming moves (or, for
    // the WIP row, its counts) — not on every change of the model.
    // `current`: the core's selected row, edged; `selected`: tinted, also when several commits are selected.
    final (current, selected, dimmed, _) = AppScope.select(context, (m) {
      final current = switch (m.snap.selection) {
        FfiSelection_WorkingTree() => node.isWip,
        FfiSelection_Commit(:final oid) => oid == node.oid,
        FfiSelection_None() => false,
      };
      return (
        current,
        m.commitSelection.isEmpty ? current : m.isCommitSelected(node.oid),
        m.findActive && !m.findOids.contains(node.oid),
        node.isWip ? (m.changeCount, m.status.staged.length) : null,
      );
    });
    final author = model.graph.authorOf(node);
    final dim = secondary(context);
    final faint = faintText(context);
    final divider = widget.dividers
        ? VerticalDivider(width: 1, thickness: 1, color: separator(context).withValues(alpha: 0.5))
        : const SizedBox.shrink();

    final content = Row(children: [
      SizedBox(width: widget.graphWidth),
      divider,
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: _messageCell(context, model, selected, dim),
        ),
      ),
      if (!node.isWip && widget.columns.contains(GraphColumn.author)) ...[
        divider,
        SizedBox(
          width: _authorWidth,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Tooltip(
              message: '${author.name} <${author.email}>',
              waitDuration: Motion.rowTip,
              child: Row(children: [
                Avatar(author.name, size: 18),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(author.name.split(' ').first,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: dim)),
                ),
              ]),
            ),
          ),
        ),
      ],
      if (!node.isWip && widget.columns.contains(GraphColumn.date)) ...[
        divider,
        SizedBox(
          width: _whenWidth,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Tooltip(
              message: Fmt.absolute(node.time),
              child: Text(Fmt.relative(node.time),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: faint)),
            ),
          ),
        ),
      ],
      if (!node.isWip && widget.columns.contains(GraphColumn.sha)) ...[
        divider,
        SizedBox(
          width: _shaWidth,
          child: Text(node.shortOid, maxLines: 1, style: mono(context, size: 11, color: faint)),
        ),
      ],
    ]);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        onSecondaryTapDown: node.isWip
            ? null
            : (details) {
                final m = AppScope.read(context);
                final oids = m.commitsActingOn(node.oid);
                if (oids.length > 1) {
                  showContextMenu(context, details.globalPosition, selectedCommitsMenuEntries(m, oids));
                  return;
                }
                showContextMenu(
                  context,
                  details.globalPosition,
                  commitMenuEntries(
                    m,
                    node.oid,
                    branches: node.refs
                        .where((r) => r.kind == FfiRefKind.localBranch || r.kind == FfiRefKind.remoteBranch)
                        .toList(),
                    tags: node.refs.where((r) => r.kind == FfiRefKind.tag).toList(),
                  ),
                );
              },
        child: AnimatedContainer(
          duration: Motion.hover(context, selected || _hovered),
          color: selected
              ? selectionColor(context)
              : _hovered
                  ? hoverColor(context)
                  : null,
          // The selected row also gets an accent edge, so it holds the eye
          // even where the tint is faint.
          foregroundDecoration: selected && current
              ? BoxDecoration(border: Border(left: BorderSide(color: accent(context), width: 3)))
              : null,
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontSize: 12.5),
            // While finding (⌘F), the commits that don't match step back.
            child: AnimatedOpacity(
              duration: Motion.of(context, Motion.fast),
              opacity: dimmed ? 0.35 : 1,
              child: content,
            ),
          ),
        ),
      ),
    );
  }

  /// Ref pills (three at most, then "+N"), then the summary — or, for the
  /// WIP row, "Uncommitted changes" with its file and staged counts.
  Widget _messageCell(BuildContext context, AppModel model, bool selected, Color dim) {
    final node = widget.node;
    if (node.isWip) return _wipCell(model);
    final refs = node.refs.take(3).toList();
    final colors = model.laneColors;
    // The commit's lane color, as the graph paints its dot.
    final lane = colors[(node.parents.isNotEmpty ? node.parents.first.color : node.column) % colors.length];
    return LayoutBuilder(builder: (context, constraints) {
      // Pills share at most ~60% of the column so the message stays readable;
      // too narrow for a readable pill, they all go to the "+N".
      double share(int n) => n == 0
          ? 0.0
          : ((constraints.maxWidth * 0.6 - 6 * n - (node.refs.length > n ? 28 : 0)) / n).clamp(0.0, 180.0);
      final fits = share(refs.length) >= 48;
      final shown = fits ? refs : const <FfiRefLabel>[];
      final extra = node.refs.length - shown.length;
      final pillMax = share(shown.length);
      return Row(children: [
        for (final label in shown) ...[
          ConstrainedBox(constraints: BoxConstraints(maxWidth: pillMax), child: RefPill(label, color: lane)),
          const SizedBox(width: 6),
        ],
        if (extra > 0) ...[
          Tooltip(
            message: node.refs.skip(shown.length).map((r) => r.name).join(', '),
            child: Text('+$extra', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: dim)),
          ),
          const SizedBox(width: 6),
        ],
        // A "[DEV] …" prefix steps back, so the eye lands on the message.
        if (_prefix.firstMatch(node.summary) case final m?) ...[
          Text(m[1]!,
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                  color: faintText(context))),
          const SizedBox(width: 7),
          Expanded(child: _summary(m[2]!, selected, node.parents.length > 1, dim)),
        ] else
          Expanded(child: _summary(node.summary, selected, node.parents.length > 1, dim)),
        const SizedBox(width: 12),
      ]);
    });
  }

  /// A commit's summary; a merge commit's is dimmed (it says nothing new).
  static Widget _summary(String text, bool selected, bool merge, Color dim) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
          color: merge ? dim : null,
        ),
      );

  /// A bracketed tag opening a summary: "[DEV] Add …" → ("DEV", "Add …").
  static final _prefix = RegExp(r'^\[([A-Za-z]{2,6})\]\s*(\S.*)$');

  /// "Uncommitted changes  [6 files] [2 staged]".
  Widget _wipCell(AppModel model) {
    final files = model.changeCount;
    final staged = model.status.staged.length;
    return Row(children: [
      Flexible(
        child: Text(tr('Uncommitted changes'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ),
      if (files > 0) ...[
        const SizedBox(width: 10),
        Flexible(child: SoftChip(files == 1 ? tr('1 file') : tr('%lld files', [files]), color: warnText(context))),
      ],
      if (staged > 0) ...[
        const SizedBox(width: 6),
        Flexible(child: SoftChip(staged == 1 ? tr('1 staged') : tr('%lld staged', [staged]), color: Palette.add)),
      ],
    ]);
  }
}

/// A ref decorating a commit, in its commit's lane `color`: the checked-out
/// branch filled with a check (the one strong label of the graph), local
/// branches lightly tinted, remote branches the same with a cloud and a
/// hairline in their color, tags in the tag color with a tag icon.
class RefPill extends StatelessWidget {
  const RefPill(this.label, {super.key, required this.color});
  final FfiRefLabel label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final head = label.kind == FfiRefKind.head;
    final (tint, icon) = switch (label.kind) {
      FfiRefKind.head => (color, Icons.check_rounded),
      FfiRefKind.localBranch => (color, null),
      FfiRefKind.remoteBranch => (color, Icons.cloud_outlined),
      FfiRefKind.tag => (Palette.tag, Icons.sell_outlined),
    };
    final fg = head ? Theme.of(context).colorScheme.onPrimary : tint;
    return Tooltip(
      message: label.name,
      waitDuration: Motion.rowTip,
      child: Container(
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          color: head ? tint : tint.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.16 : 0.10),
          borderRadius: BorderRadius.circular(5),
          border: label.kind == FfiRefKind.remoteBranch ? Border.all(color: tint.withValues(alpha: 0.35)) : null,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 11, color: fg), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg, height: 1.2),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A link-styled text button.
class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Text(label, style: TextStyle(color: accent(context), fontSize: 13)),
        ),
      );
}
