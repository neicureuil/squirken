/// A file in a list: name (dimmed folder), trailing accessories, change letter,
/// shared by the inspectors and the diff header.
/// Also the small count badge the inspector and the graph rows share.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../theme.dart';
import 'pressable.dart';

/// How far each file-tree level is indented.
const double treeIndent = 14;

class FileRow extends StatefulWidget {
  const FileRow({
    super.key,
    required this.path,
    required this.change,
    required this.active,
    this.cursor = false,
    this.selected = false,
    this.onDoubleTap,
    this.drag,
    this.dragLabel,
    this.leading,
    this.trailing,
    this.hoverTrailing,
    this.onTap,
    this.onSecondaryTapDown,
    this.depth = 0,
    this.showFolder = true,
  });

  /// Indent level in a file tree.
  final int depth;

  /// Shows the dimmed folder after the name (not in a tree, where the
  /// folder rows already say it).
  final bool showFolder;

  final String path;

  /// The change letter (none for a file that isn't a change, in the file browser).
  final FfiChangeKind? change;
  final bool active;

  /// The keyboard is on this row (↑ / ↓ in the inspector's files): outlined,
  /// and scrolled into view when it gets there.
  final bool cursor;

  /// One of several picked files (⌘-click / ⇧-click): highlighted like the
  /// open one.
  final bool selected;

  /// A second click right after the first (which still runs `onTap`).
  final VoidCallback? onDoubleTap;

  /// What dragging the row carries (null: not draggable), and the text of
  /// the chip that follows the pointer (the file name when null).
  final Object? drag;
  final String? dragLabel;

  /// Before the badge, inside the row's highlight (a staging checkbox).

  final Widget? leading;
  final Widget? trailing;

  /// Shown before `trailing` only while the pointer is over the row (quick
  /// actions that would clutter every row).
  final Widget? hoverTrailing;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onSecondaryTapDown;

  @override
  State<FileRow> createState() => _FileRowState();
}

class _FileRowState extends State<FileRow> {
  bool _hovered = false;
  DateTime? _lastTap;

  static const _doubleClick = Duration(milliseconds: 350);

  /// The first click acts at once (no waiting to see whether a second one
  /// follows); a second one within the double-click delay runs `onDoubleTap`.
  /// Clicks with ⌘ / Ctrl / ⇧ pick files and never pair up.
  void _tap() {
    final keys = HardwareKeyboard.instance;
    final now = DateTime.now();
    final last = _lastTap;
    final plain = !(keys.isShiftPressed || keys.isMetaPressed || keys.isControlPressed);
    if (plain && widget.onDoubleTap != null && last != null && now.difference(last) < _doubleClick) {
      _lastTap = null;
      widget.onDoubleTap!();
      return;
    }
    _lastTap = plain ? now : null;
    widget.onTap?.call();
  }

  @override
  void didUpdateWidget(FileRow old) {

    super.didUpdateWidget(old);
    if (widget.cursor && !old.cursor) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // Each call only scrolls when the row is cut off on that side.
        Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
        Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cut = widget.path.lastIndexOf('/');
    final name = cut < 0 ? widget.path : widget.path.substring(cut + 1);
    final dir = cut < 0 || !widget.showFolder ? '' : widget.path.substring(0, cut);
    final row = Tooltip(
      message: widget.path,
      waitDuration: Motion.rowTip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Pressable(
          onTap: widget.onTap == null && widget.onDoubleTap == null ? null : _tap,
          onSecondaryTapDown: widget.onSecondaryTapDown,
          selected: widget.active || widget.selected,
          mouseCursor: MouseCursor.defer,
          child: AnimatedContainer(
            duration: Motion.hover(context, widget.active || widget.selected || widget.cursor || _hovered),
            height: 28,
            // One pixel less than the 6 px inset: the (usually transparent)
            // cursor outline takes it.
            padding: EdgeInsets.only(left: 5 + widget.depth * treeIndent, right: 5),
            decoration: BoxDecoration(
              color: widget.active || widget.selected
                  ? selectionColor(context)
                  : _hovered || widget.cursor
                      ? hoverColor(context)
                      : null,
              border: Border.all(
                color: widget.cursor ? accent(context).withValues(alpha: 0.6) : accent(context).withValues(alpha: 0),
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(children: [
              if (widget.leading case final leading?) ...[leading, const SizedBox(width: 4)] else const SizedBox(width: 4),
              // Name and folder share what the trailing accessories and the
              // change letter (last, so the names line up) leave; the name
              // gets the larger share.
              Expanded(
                child: Row(children: [
                  Flexible(
                    flex: 3,
                    child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                  ),
                  if (dir.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      flex: 2,
                      child: Text(
                        dir,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: faintText(context)),
                      ),
                    ),
                  ],
                ]),
              ),
              const SizedBox(width: 6),
              if (_hovered && widget.hoverTrailing != null) ...[widget.hoverTrailing!, const SizedBox(width: 6)],
              if (widget.trailing case final trailing?) ...[trailing, const SizedBox(width: 4)],
              if (widget.change case final change?) ChangeBadge(change),
            ]),
          ),
        ),
      ),
    );
    final drag = widget.drag;
    if (drag == null) return row;
    return Draggable<Object>(
      data: drag,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: DragChip(widget.dragLabel ?? name),
      child: row,
    );
  }
}

/// The chip that follows the pointer during a drag (a file, "3 files", a
/// branch).
class DragChip extends StatelessWidget {
  const DragChip(this.label, {super.key, this.icon = Icons.insert_drive_file_outlined});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Transform.translate(
      // Off the pointer's tip, so the drop target stays visible.
      offset: const Offset(12, 8),
      child: Material(
        elevation: 6,
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: BorderSide(color: accent(context).withValues(alpha: 0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: accent(context)),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: scheme.onSurface)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A count ("6", "6 files", "2 staged") as plain colored text.
class CountBadge extends StatelessWidget {
  const CountBadge(this.text, {super.key, required this.color});
  final String text;
  final Color color;

  /// Plain colored text, no capsule — counts stay readable without weighing
  /// on the row.
  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: 1,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: color, height: 1.4),
      );
}

/// A count on a soft capsule of its color ("6 files", "2 staged"): for a
/// row that has room to say it a little louder than a `CountBadge`.
class SoftChip extends StatelessWidget {
  const SoftChip(this.text, {super.key, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.16 : 0.11),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color, height: 1.25),
        ),
      );
}
