/// Every repository of the active workspace at a glance (the workspace's
/// name is the toolbar title; Fetch all / Pull all are in the toolbar):
/// filter chips, then a table with each repository's branch, sync and local
/// state, last commit and the one action it most needs.
library;

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../core_text.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'diff_pane.dart';
import 'file_row.dart';
import 'menus.dart';
import 'rows.dart';
import 'sidebar.dart';
import 'workspace_changes.dart';

/// Mode switch, filter chips + Add header, then the repository table (or an
/// empty state) — or, in the Changes mode, every repository's changes side
/// by side (`WorkspaceChangesView`).
class OverviewView extends StatelessWidget {
  const OverviewView({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (rows, filter, mode) =
        AppScope.select(context, (m) => (m.snap.overview, m.overviewFilter, m.overviewMode));
    final shown = rows.where((r) => _matches(filter, r)).toList();
    final changesMode = rows.isNotEmpty && mode == OverviewMode.changes;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, header) => Row(children: [
          if (rows.isNotEmpty) ...[
            Segmented<OverviewMode>(
              value: mode,
              options: [for (final m in OverviewMode.values) (m, m.label)],
              onChanged: (m) => model.overviewMode = m,
            ),
            const SizedBox(width: 14),
          ],
          if (changesMode)
            const Spacer()
          else if (rows.isNotEmpty)
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final f in OverviewFilter.values)
                  _FilterChip(
                    label: f.label,
                    count: rows.where((r) => _matches(f, r)).length,
                    selected: f == filter,
                    onTap: () {
                      model.overviewFilter = f;
                      model.changed();
                    },
                  ),
              ]),
            )
          else
            const Spacer(),
          const SizedBox(width: 12),
          // Narrow: an icon, so the filters keep their room.
          AddRepoMenu(showLabel: header.maxWidth >= 860),
        ])),
        const SizedBox(height: 14),
        Expanded(
          child: rows.isEmpty
              ? const _EmptyState()
              : changesMode
                  ? const WorkspaceChangesView()
                  : shown.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.filter_list, size: 40, color: secondary(context)),
                        const SizedBox(height: 10),
                        Text(tr('No repositories match this filter.'),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                      ]),
                    )
                  : _Table(rows: shown),
        ),
      ]),
    );
  }

  static bool _matches(OverviewFilter filter, FfiOverviewRow row) {
    final s = row.summary;
    return filter == OverviewFilter.all || (s != null && filter.matches(s));
  }
}

/// A rounded filter chip with its count; the selected one is filled with the
/// text color.
class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.count, required this.selected, required this.onTap});
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.surface : scheme.onSurface;
    final dim = selected ? scheme.surface.withValues(alpha: 0.6) : tertiary(context);
    return Material(
      color: selected ? scheme.onSurface : scheme.surface,
      shape: StadiumBorder(side: selected ? BorderSide.none : BorderSide(color: separator(context))),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: fg)),
            const SizedBox(width: 6),
            Text('$count',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: dim,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ),
      ),
    );
  }
}

/// Column proportions, minimum widths, and the fixed action column.
const _flex = [24, 14, 12, 16, 30];
const _minWidths = [200.0, 120.0, 90.0, 130.0, 200.0];
const _actionWidth = 104.0;

/// The repository table: header + one row per repository. Double-click
/// opens; right-click offers open / reveal / remove.
class _Table extends StatelessWidget {
  const _Table({required this.rows});
  final List<FfiOverviewRow> rows;

  @override
  Widget build(BuildContext context) {
    final minWidth = _minWidths.reduce((a, b) => a + b) + _actionWidth + 24;
    TextStyle head() =>
        TextStyle(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: tertiary(context));
    Widget label(String text) => Text(text.toUpperCase(), maxLines: 1, overflow: TextOverflow.clip, style: head());
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth < minWidth ? minWidth : constraints.maxWidth;
      final table = SizedBox(
        width: width,
        child: Column(children: [
          Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: separator(context)))),
            child: _cells([
              label(tr('Repository')),
              label(tr('Branch')),
              label(tr('Sync')),
              label(tr('Local')),
              label(tr('Last commit')),
              const SizedBox.shrink(),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: rows.length,
              itemBuilder: (_, i) => _Row(key: ValueKey(rows[i].path), row: rows[i]),
            ),
          ),
        ]),
      );
      if (width == constraints.maxWidth) return table;
      return SingleChildScrollView(scrollDirection: Axis.horizontal, child: table);
    });
  }
}

/// Lays out the five flexible columns, then the fixed action column.
Widget _cells(List<Widget> children) => Row(children: [
      for (var i = 0; i < _flex.length; i++)
        Expanded(
          flex: _flex[i],
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Align(alignment: Alignment.centerLeft, child: children[i]),
          ),
        ),
      SizedBox(width: _actionWidth, child: Align(alignment: Alignment.centerRight, child: children[_flex.length])),
    ]);

/// `path` with the home directory shown as `~` (only a whole leading
/// directory: `/Users/ali` doesn't shorten `/Users/alice/x`).
String homeRelative(String path, [String? homeDir]) {
  var home = homeDir ?? Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  if (home == null || home.isEmpty) return path;
  while (home!.length > 1 && (home.endsWith('/') || home.endsWith(r'\'))) {
    home = home.substring(0, home.length - 1);
  }
  if (path == home) return '~';
  if (!path.startsWith(home)) return path;
  final next = path[home.length];
  return next == '/' || next == r'\' ? '~${path.substring(home.length)}' : path;
}

class _Row extends StatefulWidget {
  const _Row({super.key, required this.row});
  final FfiOverviewRow row;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final row = widget.row;
    final s = row.summary;
    final open = AppScope.select(context, (m) => m.isOpen(row.path));
    const figures = [FontFeature.tabularFigures()];
    final dim = TextStyle(fontSize: 12, color: tertiary(context));
    TextStyle count(Color c) => TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c, fontFeatures: figures);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: () => model.open(row.path),
        onSecondaryTapDown: (d) => showContextMenu(context, d.globalPosition, repoMenuEntries(model, row.path)),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: open
                ? selectionColor(context)
                : _hovered
                    ? hoverColor(context)
                    : null,
            border: Border(bottom: BorderSide(color: separator(context).withValues(alpha: 0.6))),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontSize: 12.5),
            child: _cells([
              // Repository
              Row(children: [
                Icon(open ? Icons.folder_open : Icons.folder_outlined, size: 17,
                    color: open ? accent(context) : tertiary(context)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(row.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 1),
                      _HeadTruncatedText(homeRelative(row.path),
                          style: TextStyle(fontSize: 11, color: tertiary(context))),
                    ],
                  ),
                ),
              ]),
              // Branch
              if (s != null)
                s.operation != null
                    ? CountBadge(CoreText.translate(s.operation!), color: Palette.remove)
                    : Row(children: [
                        Icon(Icons.call_split, size: 13, color: tertiary(context)),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(s.headBranch ?? (s.detached ? tr('detached') : '—'),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ])
              else if (row.error != null)
                Tooltip(
                  message: CoreText.translate(row.error!),
                  child: Text(tr('Unavailable'), style: const TextStyle(color: Palette.remove)),
                )
              else
                Text(tr('Checking…'), style: dim),
              // Sync
              if (s == null)
                const SizedBox.shrink()
              else if (!s.hasUpstream)
                Text(tr('no upstream'), style: dim)
              else if (s.ahead == 0 && s.behind == 0)
                Text(tr('up to date'), style: dim.copyWith(color: Palette.add))
              else
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (s.behind > 0) _SyncCapsule('↓${s.behind}', color: accent(context), style: count),
                  if (s.ahead > 0 && s.behind > 0) const SizedBox(width: 6),
                  if (s.ahead > 0) _SyncCapsule('↑${s.ahead}', color: Palette.add, style: count),
                ]),
              // Local
              if (s == null)
                const SizedBox.shrink()
              else if (s.conflicts > 0)
                CountBadge(s.conflicts == 1 ? tr('1 conflict') : tr('%u conflicts', [s.conflicts]), color: Palette.remove)
              else if (s.changes > 0)
                CountBadge(s.changes == 1 ? tr('1 change') : tr('%u changes', [s.changes]), color: warnText(context))
              else
                Text(tr('clean'), style: dim),
              // Last commit
              if (s?.lastSummary != null)
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s!.lastSummary!, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (s.lastTime != null)
                      Text(Fmt.relative(s.lastTime!), style: TextStyle(fontSize: 11, color: tertiary(context))),
                  ],
                )
              else
                const SizedBox.shrink(),
              // Action
              if (s != null) _RowAction(path: row.path, summary: s) else const SizedBox.shrink(),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The one thing a repository most needs: resolve its conflicts (or
/// interrupted operation), pull, push — or just open it.
class _RowAction extends StatelessWidget {
  const _RowAction({required this.path, required this.summary});
  final String path;
  final FfiRepoSummary summary;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final s = summary;
    final idle = AppScope.select(context, (m) => m.snap.transfer == null);
    if (s.blocked) {
      return _ActionButton(label: tr('Resolve'), color: Palette.remove, onTap: () => model.open(path));
    }
    if (s.behind > 0) {
      return _ActionButton(
        label: tr('Pull %lld', [s.behind]),
        color: accent(context),
        onTap: idle ? () => model.openThen(path, const FfiCommand.pull()) : null,
      );
    }
    if (s.ahead > 0) {
      return _ActionButton(
        label: tr('Push %lld', [s.ahead]),
        color: accent(context),
        onTap: idle ? () => model.openThen(path, const FfiCommand.push()) : null,
      );
    }
    return _ActionButton(label: tr('Open'), onTap: () => model.open(path));
  }
}

/// A compact row button: filled with `color`, or outlined when it has none.
class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onTap, this.color});
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filled = color != null;
    final enabled = onTap != null;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(7),
      side: filled ? BorderSide.none : BorderSide(color: separator(context)),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: filled ? color : scheme.surface,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: filled ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One line of text that drops its *beginning* when too long ("…/repos/x"),
/// like `truncationMode(.head)`. The cut is measured once per (text, width,
/// style, scale), not on every rebuild.
class _HeadTruncatedText extends StatefulWidget {
  const _HeadTruncatedText(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  State<_HeadTruncatedText> createState() => _HeadTruncatedTextState();
}

class _HeadTruncatedTextState extends State<_HeadTruncatedText> {
  (String, double, TextStyle, TextScaler, TextDirection)? _measuredFor;
  String _shown = '';

  String _fit(BuildContext context, double maxWidth) {
    final text = widget.text;
    final scale = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final effective = DefaultTextStyle.of(context).style.merge(widget.style);
    final key = (text, maxWidth, effective, scale, direction);
    if (_measuredFor == key) return _shown;
    final painter = TextPainter(maxLines: 1, textDirection: direction, textScaler: scale);
    bool fits(String s) {
      painter
        ..text = TextSpan(text: s, style: effective)
        ..layout();
      return painter.width <= maxWidth;
    }

    var shown = text;
    if (maxWidth.isFinite && !fits(text)) {
      // The longest tail that fits after an ellipsis.
      var lo = 0, hi = text.length;
      while (lo < hi) {
        final mid = (lo + hi + 1) ~/ 2;
        if (fits('…${text.substring(text.length - mid)}')) {
          lo = mid;
        } else {
          hi = mid - 1;
        }
      }
      shown = '…${text.substring(text.length - lo)}';
    }
    painter.dispose();
    _measuredFor = key;
    return _shown = shown;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => Text(_fit(context, constraints.maxWidth),
            maxLines: 1, softWrap: false, overflow: TextOverflow.clip, style: widget.style),
      );
}

/// No repository in the workspace yet: add, clone or scan.
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.create_new_folder_outlined, size: 44, color: secondary(context)),
          const SizedBox(height: 12),
          Text(tr('Add your first repository'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Text(
            tr('A workspace groups the repositories you work on together, so you can see and sync them at a glance.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: secondary(context)),
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            FilledButton(onPressed: model.pickRepository, child: Text(tr('Add repository…'))),
            OutlinedButton(onPressed: () => model.openSheet(const CloneSheet()), child: Text(tr('Clone…'))),
            OutlinedButton(onPressed: model.scanFolder, child: Text(tr('Scan folder…'))),
          ]),
        ]),
      ),
    );
  }
}

/// An ahead / behind count in a small tinted capsule.
class _SyncCapsule extends StatelessWidget {
  const _SyncCapsule(this.text, {required this.color, required this.style});
  final String text;
  final Color color;
  final TextStyle Function(Color) style;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(5)),
        child: Text(text, style: style(color)),
      );
}
