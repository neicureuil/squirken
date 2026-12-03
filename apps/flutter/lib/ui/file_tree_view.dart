/// The inspector's file lists shown flat or as a folder tree
/// (`UiPrefs.fileTree`): the list/tree toggle, folder rows, and the builder
/// that lays a list out either way.
library;

import 'package:material_ui/material_ui.dart';

import 'motion.dart';

import '../l10n/l10n.dart';
import '../model/file_tree.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'file_row.dart';
import 'pressable.dart';

/// The rows of `items`: one per file when flat; folders (collapsible, keyed
/// `listKey:path` in `AppModel.collapsedFileFolders`) and indented files in
/// tree mode. `fileRow` builds a file's row (`depth`, and whether to show its
/// folder); `folderLeading` / `folderMenu` add a folder's checkbox / menu.
/// `context` follows the list / tree pref and the folded folders.
/// The rows are only widget descriptions: show them through `FileListView`
/// (or its sliver), which builds the visible ones alone.
/// A prebuilt `tree` (big lists) shows as a tree whatever the pref, its folders starting folded.
List<Widget> fileListRows<T>(
  BuildContext context, {
  List<T> items = const [],
  List<TreeNode<T>>? tree,
  required String Function(T) pathOf,
  required String listKey,
  required Widget Function(T item, int depth, bool showFolder) fileRow,
  Widget? Function(TreeNode<T> folder)? folderLeading,
  void Function(TreeNode<T> folder, Offset position)? folderMenu,
}) {
  final model = AppScope.read(context);
  final (asTree, _) = AppScope.select(context, (m) => (m.prefs.fileTree, m.foldersRev));
  if (!asTree && tree == null) return [for (final item in items) fileRow(item, 0, true)];
  final startFolded = tree != null;
  // The folders whose state isn't the default one (folded, or unfolded when `startFolded`).
  final toggled = {
    for (final key in model.collapsedFileFolders)
      if (key.startsWith('$listKey:')) key.substring(listKey.length + 1),
  };
  return [
    for (final row in flattenTree(tree ?? buildFileTree(items, pathOf), toggled, startFolded: startFolded))
      if (row.node.isFolder)
        FolderRow(
          key: ValueKey('folder:${row.node.path}'),
          name: row.node.name,
          depth: row.depth,
          expanded: toggled.contains(row.node.path) == startFolded,
          fileCount: row.node.files.length,
          leading: folderLeading?.call(row.node),
          onTap: () => model.toggleFileFolder('$listKey:${row.node.path}'),
          onSecondaryTapDown: folderMenu == null ? null : (d) => folderMenu(row.node, d.globalPosition),
        )
      else
        fileRow(row.node.item as T, row.depth, false),
  ];
}

/// The height of a file row (`FileRow`) and of a folder row, plus the 1px
/// gap under each, in a `FileListView`.
const double fileRowExtent = 29;
const double folderRowExtent = 27;

double _extentOf(Widget row) => row is FolderRow ? folderRowExtent : fileRowExtent;

Widget _spaced(Widget row) => Padding(padding: const EdgeInsets.only(bottom: 1), child: row);

/// `fileListRows` as a lazy list: rows of fixed heights, built only while
/// on screen.
class FileListView extends StatelessWidget {
  const FileListView({super.key, required this.rows, this.padding});
  final List<Widget> rows;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => ListView.builder(
        padding: padding,
        itemCount: rows.length,
        itemExtentBuilder: (i, _) => i < rows.length ? _extentOf(rows[i]) : null,
        itemBuilder: (context, i) => _spaced(rows[i]),
      );

  /// The same rows as a sliver (under a header in a `CustomScrollView`).
  static Widget sliver(List<Widget> rows) => SliverVariedExtentList.builder(
        itemCount: rows.length,
        itemExtentBuilder: (i, _) => i < rows.length ? _extentOf(rows[i]) : null,
        itemBuilder: (context, i) => _spaced(rows[i]),
      );
}

/// A folder of a file tree: chevron, folder icon, name, how many files it
/// holds; a click folds it.
class FolderRow extends StatefulWidget {
  const FolderRow({
    super.key,
    required this.name,
    required this.depth,
    required this.expanded,
    required this.fileCount,
    required this.onTap,
    this.leading,
    this.onSecondaryTapDown,
  });

  final String name;
  final int depth;
  final bool expanded;
  final int fileCount;
  final VoidCallback onTap;
  final Widget? leading;
  final GestureTapDownCallback? onSecondaryTapDown;

  @override
  State<FolderRow> createState() => _FolderRowState();
}

class _FolderRowState extends State<FolderRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dim = faintText(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Pressable(
        onTap: widget.onTap,
        onSecondaryTapDown: widget.onSecondaryTapDown,
        mouseCursor: MouseCursor.defer,
        child: AnimatedContainer(
          duration: Motion.hover(context, _hovered),
          height: 26,
          padding: EdgeInsets.only(left: 6 + widget.depth * treeIndent, right: 6),
          decoration: BoxDecoration(
            color: _hovered ? hoverColor(context) : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(children: [
            if (widget.leading case final leading?) ...[leading, const SizedBox(width: 4)],
            Chevron(expanded: widget.expanded, size: 15, color: dim),
            const SizedBox(width: 2),
            Icon(widget.expanded ? Icons.folder_open_outlined : Icons.folder_outlined, size: 15, color: secondary(context)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: secondary(context))),
            ),
            Text('${widget.fileCount}', style: TextStyle(fontSize: 11, color: dim)),
          ]),
        ),
      ),
    );
  }
}

/// List / tree switch for the inspector's file lists (`UiPrefs.fileTree`):
/// two segments on a raised track, like the diff's layout switch. Their
/// glyphs are drawn here (plain strokes, the weight of the app's text) —
/// the stock list / tree icons read as heavier than the rest of the chrome.
class FileListToggle extends StatelessWidget {
  const FileListToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = AppScope.read(context).prefs;
    AppScope.select(context, (m) => m.prefs.fileTree);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final raised = theme.brightness == Brightness.dark ? scheme.surfaceContainerHighest : scheme.surface;
    Widget option(bool tree, String tip) {
      final on = prefs.fileTree == tree;
      return Tooltip(
        message: tip,
        child: Pressable(
            onTap: () => prefs.fileTree = tree,
            selected: on,
            label: tip,
            radius: 5,
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.fast),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: raised.withValues(alpha: on ? 1 : 0),
                borderRadius: BorderRadius.circular(5),
              ),
              child: CustomPaint(
                size: const Size(14, 12),
                painter: _LayoutGlyph(tree: tree, color: on ? scheme.onSurface : scheme.outline),
              ),
            ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(7)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        option(false, tr('List view')),
        option(true, tr('Tree view')),
      ]),
    );
  }
}

/// Three rows: aligned for the list, the last two indented for the tree.
class _LayoutGlyph extends CustomPainter {
  const _LayoutGlyph({required this.tree, required this.color});
  final bool tree;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final indent = tree ? 4.0 : 0.0;
    for (var i = 0; i < 3; i++) {
      final y = 2.0 + i * 4;
      final from = 1.0 + (i == 0 ? 0 : indent);
      // The tree's top row is its folder: shorter than the files under it.
      final to = size.width - 1 - (tree && i == 0 ? 4 : 0);
      canvas.drawLine(Offset(from, y), Offset(to, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LayoutGlyph old) => old.tree != tree || old.color != color;
}
