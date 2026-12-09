/// What the diff area shows: the conflict resolver, the editor, an image
/// preview, or the text diff (split or unified), with hunk actions.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/diff_rows.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'pressable.dart';
import 'shell.dart';

/// Dimmer than `secondary`: line numbers, empty placeholders.
Color _tertiary(BuildContext context) => faintText(context);

/// The diff column: conflict resolver, or header + body for the requested file.
class DiffPane extends StatelessWidget {
  const DiffPane({super.key, this.hint = 'Select a file to see its diff'});

  /// The localization key shown when no file is selected.
  final String hint;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (conflict, request, _, _, _, _) = AppScope.select(
      context,
      (m) => (m.conflict, m.snap.diffRequest, m.snap.edit == null, m.diff, m.diffShowSource, m.diffLayout),
    );
    if (conflict != null && model.snap.edit == null) {
      return ConflictView(file: conflict);
    }
    if (request != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DiffHeader(request: request),
          const Divider(height: 1),
          Expanded(child: _body(context, model, request)),
        ],
      );
    }
    return Unavailable(icon: Icons.find_in_page_outlined, title: tr(hint));
  }

  Widget _body(BuildContext context, AppModel model, FfiDiffRequest request) {
    final diff = model.diff;
    if (model.snap.edit != null) return const EditorView();
    if (diff == null || diff.path != request.path) {
      return const Center(child: CircularProgressIndicator());
    }
    final image = diff.image;
    if (image != null && !(image.kind == FfiImageKind.svg && model.diffShowSource)) {
      return ImageDiffView(image: image, decoded: model.diffImages);
    }
    if (diff.binary) return _note(context, tr('Binary file — no text diff'));
    if (diff.tooLarge) return _note(context, tr('Diff too large to show'));
    if (diff.empty) return _note(context, tr('No changes'));
    // The diff in the other layout is on its way: no empty rows flash meanwhile.
    if (model.diffLayoutHeld != model.diffLayout) return const Center(child: CircularProgressIndicator());
    final action = _hunkAction(request);
    return model.diffLayout == DiffLayout.sideBySide
        ? SplitDiff(rows: diff.rows, action: action)
        : UnifiedDiff(rows: model.unifiedRows, action: action);
  }

  Widget _note(BuildContext context, String text) =>
      Center(child: Text(text, style: TextStyle(color: secondary(context))));

  /// Hunks of a working-tree file can be staged / discarded (unstaged side)
  /// or unstaged (staged side).
  HunkSide? _hunkAction(FfiDiffRequest request) => switch (request) {
        FfiDiffRequest_Unstaged() => HunkSide.unstaged,
        FfiDiffRequest_Staged() => HunkSide.staged,
        FfiDiffRequest_Commit() => null,
      };
}

enum HunkSide { unstaged, staged }

/// A centered icon + title (+ detail).
class Unavailable extends StatelessWidget {
  const Unavailable({super.key, required this.icon, required this.title, this.detail});
  final IconData icon;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 40, color: secondary(context)),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
            if (detail != null) ...[
              const SizedBox(height: 6),
              Text(detail!, textAlign: TextAlign.center, style: TextStyle(color: secondary(context))),
            ],
          ]),
        ),
      );
}

/// The 44px strip above the diff / conflict, on the content surface.
class HeaderBar extends StatelessWidget {
  const HeaderBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        height: 44,
        color: Theme.of(context).colorScheme.surface,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: _spaced(children, 10)),
      );
}

/// The "‹ Graph  Esc" back button shared by the diff and conflict headers.
class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) => ChromeButton(
        icon: Icons.chevron_left,
        label: tr('Graph'),
        hint: tr('Esc'),
        tooltip: tr('Back to the graph (Esc)'),
        height: 28,
        fontSize: 12,
        onPressed: () => AppScope.read(context).closeDiffFocus(),
      );
}

/// A file path as a dimmed folder and the file name in bold.
class PathLabel extends StatelessWidget {
  const PathLabel(this.path, {super.key});
  final String path;

  @override
  Widget build(BuildContext context) {
    final slash = path.lastIndexOf('/');
    return Text.rich(
      TextSpan(children: [
        if (slash >= 0) TextSpan(text: path.substring(0, slash + 1), style: TextStyle(color: _tertiary(context))),
        TextSpan(text: path.substring(slash + 1), style: const TextStyle(fontWeight: FontWeight.w600)),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12.5),
    );
  }
}

/// A segmented control: a raised track, the selected segment on the surface.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.value, required this.options, required this.onChanged, this.glyph});
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  /// Draws a segment as a glyph in `color` instead of its label, which
  /// becomes its tooltip.
  final Widget Function(T value, Color color)? glyph;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final on = theme.brightness == Brightness.dark ? scheme.surfaceContainerHighest : scheme.surface;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(7)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (v, label) in options)
          Pressable(
              onTap: () => onChanged(v),
              selected: v == value,
              label: glyph == null ? null : label,
              radius: 5,
              child: AnimatedContainer(
                duration: Motion.of(context, Motion.fast),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: on.withValues(alpha: v == value ? 1 : 0),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: glyph == null
                    ? Text(label,
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: v == value ? scheme.onSurface : secondary(context)))
                    : Tooltip(
                        message: label,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: glyph!(v, v == value ? scheme.onSurface : scheme.outline),
                        ),
                      ),
              ),
          ),
      ]),
    );
  }
}

/// The diff layouts as glyphs: two panes side by side, or one pane over the
/// other (plain strokes, like the file lists' list / tree switch).
class _DiffLayoutGlyph extends CustomPainter {
  const _DiffLayoutGlyph({required this.split, required this.color});
  final bool split;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    const r = Radius.circular(1.6);
    final w = size.width, h = size.height;
    final panes = split
        ? [Rect.fromLTRB(0.7, 0.7, w / 2 - 1.3, h - 0.7), Rect.fromLTRB(w / 2 + 1.3, 0.7, w - 0.7, h - 0.7)]
        : [Rect.fromLTRB(0.7, 0.7, w - 0.7, h / 2 - 1.3), Rect.fromLTRB(0.7, h / 2 + 1.3, w - 0.7, h - 0.7)];
    for (final pane in panes) {
      canvas.drawRRect(RRect.fromRectAndRadius(pane, r), paint);
    }
  }

  @override
  bool shouldRepaint(_DiffLayoutGlyph old) => old.split != split || old.color != color;
}

/// ↑ "i / n" ↓: steps through the files of the list the diff was opened
/// from (hidden when there is only one). ⌥↑ / ⌥↓ do the same.
class _FileStepper extends StatelessWidget {
  const _FileStepper();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (count, i) = AppScope.select(context, (m) {
      final (list, i) = m.diffSiblings();
      return (list.length, i);
    });
    if (count <= 1 || i < 0) return const SizedBox.shrink();
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    Widget step(IconData icon, String tip, String keys, int delta, bool enabled) => Tooltip(
          message: '$tip  $keys',
          child: InkWell(
            onTap: enabled ? () => model.showAdjacentDiff(delta) : null,
            borderRadius: BorderRadius.circular(5),
            child: Icon(icon, size: 18, color: enabled ? secondary(context) : _tertiary(context)),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      step(Icons.keyboard_arrow_up, tr('Previous file'), mac ? '⌥↑' : 'Alt+↑', -1, i > 0),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(tr('%lld / %lld', [i + 1, count]),
            style: TextStyle(
                fontSize: 11.5, color: secondary(context), fontFeatures: const [FontFeature.tabularFigures()])),
      ),
      step(Icons.keyboard_arrow_down, tr('Next file'), mac ? '⌥↓' : 'Alt+↓', 1, i < count - 1),
    ]);
  }
}

/// Back, the file's path and side (+/− counts), then file navigation, the
/// editor's state and buttons, or the preview/source and layout controls,
/// Edit and stage / unstage.
class DiffHeader extends StatelessWidget {
  const DiffHeader({super.key, required this.request});
  final FfiDiffRequest request;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (edit, diff, _, _, _) = AppScope.select(
      context,
      (m) => (m.snap.edit, m.diff, m.diffShowSource, m.diffLayout, m.conflict == null),
    );
    final kind = diff?.image?.kind;
    final textDiff = diff?.image == null || (kind == FfiImageKind.svg && model.diffShowSource);
    final children = <Widget>[
      const _BackButton(),
      // The path and what goes with it take all the room the controls
      // leave (in one flexible group: a path sharing the row with a spacer
      // would hand part of the free space to neither, and push the controls
      // off the trailing edge by as much).
      Expanded(
        child: Row(
          children: _spaced([
            Flexible(child: PathLabel(request.path)),
            ...switch (request) {
              FfiDiffRequest_Staged() => [Pill(text: tr('staged'), color: Palette.add)],
              FfiDiffRequest_Unstaged() => [Pill(text: tr('unstaged'), color: warnText(context))],
              FfiDiffRequest_Commit() => const <Widget>[],
            },
            if (edit == null && diff != null && textDiff)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text('+${diff.additions}',
                    style: const TextStyle(fontSize: 11, color: Palette.add, fontFeatures: _digits)),
                const SizedBox(width: 4),
                Text('−${diff.deletions}',
                    style: const TextStyle(fontSize: 11, color: Palette.remove, fontFeatures: _digits)),
              ]),
          ], 10),
        ),
      ),
    ];
    if (edit != null) {
      children.addAll([
        Text(
          edit.saving
              ? tr('Saving…')
              : edit.dirty
                  ? tr('Unsaved changes')
                  : tr('Editing working tree'),
          style: TextStyle(fontSize: 11, color: edit.dirty ? warnText(context) : secondary(context)),
        ),
        ChromeButton(
          label: tr('Cancel'),
          height: 28,
          fontSize: 12,
          onPressed: () => model.send(const FfiCommand.cancelEdit()),
        ),
        ChromeButton(
          label: tr('Save'),
          tooltip: tr('Save  ⌘S'),
          filled: true,
          height: 28,
          fontSize: 12,
          onPressed: !edit.dirty || edit.saving ? null : model.saveEdit,
        ),
      ]);
    } else {
      children.add(const _FileStepper());
      if (kind == FfiImageKind.svg) {
        children.add(Segmented<bool>(
          value: model.diffShowSource,
          options: [(false, tr('Preview')), (true, tr('Source'))],
          onChanged: (v) {
            model.diffShowSource = v;
            model.changed();
          },
        ));
      }
      if (textDiff) {
        children.add(Segmented<DiffLayout>(
          value: model.diffLayout,
          options: [for (final l in DiffLayout.values) (l, l.label)],
          glyph: (layout, color) => CustomPaint(
            size: const Size(15, 12),
            painter: _DiffLayoutGlyph(split: layout == DiffLayout.sideBySide, color: color),
          ),
          onChanged: (v) => model.diffLayout = v,
        ));
      }
      // Only the working-tree side of a file is editable, while it exists there.
      if (request is FfiDiffRequest_Unstaged && diff?.newPath != null && kind != FfiImageKind.raster) {
        children.add(ChromeButton(
          icon: Icons.edit_outlined,
          label: tr('Edit'),
          height: 28,
          fontSize: 12,
          onPressed: () => model.send(const FfiCommand.startEdit()),
        ));
      }
      switch (request) {
        case FfiDiffRequest_Unstaged(:final path) when model.conflict == null:
          children.add(ChromeButton(
            label: tr('Stage'),
            height: 28,
            fontSize: 12,
            onPressed: () => model.send(FfiCommand.stageFile(path: path)),
          ));
        case FfiDiffRequest_Staged(:final path):
          children.add(ChromeButton(
            label: tr('Unstage'),
            height: 28,
            fontSize: 12,
            onPressed: () => model.send(FfiCommand.unstageFile(path: path)),
          ));
        default:
          break;
      }
    }
    return HeaderBar(children: children);
  }
}

const _digits = [FontFeature.tabularFigures()];

/// `children` with a gap between each (none around a `Spacer`'s neighbors
/// beyond the gap itself, as in an `HStack(spacing:)`).
List<Widget> _spaced(List<Widget> children, double gap) => [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) SizedBox(width: gap),
        children[i],
      ],
    ];

// MARK: - Text diffs

/// A hunk header row (32px, raised): the hunk's text, then Discard (outlined
/// red, confirmed) and Stage (filled green) on the unstaged side, or Unstage
/// on the staged side.
class HunkHeader extends StatelessWidget {
  const HunkHeader({super.key, required this.index, required this.text, required this.action});
  final int index;
  final String text;
  final HunkSide? action;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    Widget button(String label, VoidCallback onPressed, {Color? color, bool filled = false}) => ChromeButton(
          label: label,
          color: color,
          filled: filled,
          height: 24,
          fontSize: 11.5,
          onPressed: onPressed,
        );
    final buttons = switch (action) {
      HunkSide.unstaged => [
          button(tr('Discard hunk'), color: Palette.remove,
              () => model.openConfirm(DiscardHunkConfirm(index: index, header: text))),
          const SizedBox(width: 6),
          button(tr('Stage hunk'), color: Palette.add, filled: true,
              () => model.send(FfiCommand.applyHunk(index: index, header: text, op: FfiHunkOp.stage))),
        ],
      HunkSide.staged => [
          button(tr('Unstage hunk'),
              () => model.send(FfiCommand.applyHunk(index: index, header: text, op: FfiHunkOp.unstage))),
        ],
      null => const <Widget>[],
    };
    // A band lightly tinted with the accent, its text in the accent: the
    // hunks stand out from the code without a heavier surface.
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: Color.alphaBlend(accent(context).withValues(alpha: 0.07), scheme.surface),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      height: 32,
      child: Row(children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: mono(context, size: 11, color: accent(context).withValues(alpha: 0.85)),
          ),
        ),
        // The hunk as patch text: a selection can't reach the rows the lazy
        // list has let go of.
        SelectionContainer.disabled(
          child: Tooltip(
            message: tr('Copy hunk'),
            child: Pressable(
              onTap: () {
                final diff = model.diff;
                if (diff != null) model.copy(hunkText(diff, index));
              },
              label: tr('Copy hunk'),
              radius: 4,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.copy_outlined, size: 13, color: secondary(context)),
              ),
            ),
          ),
        ),
        if (buttons.isNotEmpty) const SizedBox(width: 6),
        ...buttons,
      ]),
    );
  }
}

/// Side by side: two equal columns; long lines wrap inside their column, and
/// a row is as tall as its taller side.
class SplitDiff extends StatelessWidget {
  const SplitDiff({super.key, required this.rows, required this.action});
  final List<FfiSideRow> rows;
  final HunkSide? action;

  /// Every row: the list is lazy, so a long diff costs only what is on
  /// screen.
  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: ListView.builder(
        itemCount: rows.length,
        itemBuilder: (context, i) {
          return switch (rows[i]) {
            FfiSideRow_Header(:final hunk, :final text) => HunkHeader(index: hunk, text: text, action: action),
            FfiSideRow_Pair(:final left, :final right) =>
              _SplitRow(divider: separator(context), left: CodeLine.cell(left), right: CodeLine.cell(right)),
          };
        },
      ),
    );
  }
}

/// Two equal columns and a 1px divider, as tall as the taller (a stretched `Row` without `IntrinsicHeight`).
class _SplitRow extends MultiChildRenderObjectWidget {
  _SplitRow({required this.divider, required Widget left, required Widget right}) : super(children: [left, right]);
  final Color divider;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSplitRow(divider);

  @override
  void updateRenderObject(BuildContext context, _RenderSplitRow renderObject) => renderObject.divider = divider;
}

class _SplitRowData extends ContainerBoxParentData<RenderBox> {}

class _RenderSplitRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _SplitRowData>, RenderBoxContainerDefaultsMixin<RenderBox, _SplitRowData> {
  _RenderSplitRow(this._divider);

  Color _divider;
  set divider(Color c) {
    if (c == _divider) return;
    _divider = c;
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SplitRowData) child.parentData = _SplitRowData();
  }

  static double _halfOf(double width) => (width - 1) / 2;

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final half = _halfOf(width);
    final left = firstChild!, right = childAfter(left)!;
    left.layout(BoxConstraints.tightFor(width: half), parentUsesSize: true);
    right.layout(BoxConstraints.tightFor(width: half), parentUsesSize: true);
    final height = max(left.size.height, right.size.height);
    // The shorter side is laid out again at the row's height (its text keeps its line breaks).
    for (final child in [left, right]) {
      if (child.size.height != height) child.layout(BoxConstraints.tightFor(width: half, height: height));
    }
    (right.parentData! as _SplitRowData).offset = Offset(half + 1, 0);
    size = constraints.constrain(Size(width, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    context.canvas.drawRect(Rect.fromLTWH(offset.dx + _halfOf(size.width), offset.dy, 1, size.height), Paint()..color = _divider);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// One numbered line of code, wrapped to its column, tinted by its kind
/// (`null`: the blank side of a pair).
class CodeLine extends StatelessWidget {
  const CodeLine({
    super.key,
    required this.number,
    required this.text,
    required this.spans,
    required this.kind,
    this.oldNumber,
    this.unified = false,
    this.marker = true,
  });

  /// One side of a split row.
  CodeLine.cell(FfiCell? cell, {super.key})
      : number = cell?.lineno,
        text = cell?.text,
        spans = cell?.spans ?? const [],
        kind = cell?.kind,
        oldNumber = null,
        unified = false,
        marker = true;

  final int? number;
  final String? text;
  final List<FfiSpan> spans;
  final FfiLineKind? kind;

  /// Unified layout: the old line number too (every layout has a +/− marker).
  final int? oldNumber;
  final bool unified;

  /// The +/− column (a whole file, outside a diff, has none).
  final bool marker;

  @override
  Widget build(BuildContext context) {
    final style = mono(context);
    final text = this.text;
    // The blank side of a pair is hatched: nothing was there.
    if (kind == null && !unified) {
      return CustomPaint(
        painter: _Hatch(secondary(context).withValues(alpha: 0.09)),
        child: const SizedBox(height: 22, width: double.infinity),
      );
    }
    return Container(
      color: switch (kind) {
        FfiLineKind.added => Palette.addBg,
        FfiLineKind.removed => Palette.removeBg,
        FfiLineKind.context => null,
        null => secondary(context).withValues(alpha: 0.05),
      },
      constraints: const BoxConstraints(minHeight: 22),
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: DefaultTextStyle.merge(
        style: style,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (unified) _gutter(context, oldNumber),
          _gutter(context, number),
          if (marker)
            SelectionContainer.disabled(
              child: SizedBox(
                width: 16,
                child: Text(
                  kind == FfiLineKind.added
                      ? '+'
                      : kind == FfiLineKind.removed
                          ? '−'
                          : ' ',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kind == FfiLineKind.added ? Palette.add : Palette.remove),
                ),
              ),
            ),
          Expanded(
            child: text == null
                ? const SizedBox.shrink()
                : _LineSelection(
                    child: Text.rich(TextSpan(style: style, children: [
                      text.isEmpty ? const TextSpan(text: _emptyLine) : highlighted(context, text, spans),
                    ])),
                  ),
          ),
        ]),
      ),
    );
  }

  Widget _gutter(BuildContext context, int? n) => Container(
        width: 40,
        margin: const EdgeInsets.only(right: 8),
        alignment: Alignment.topRight,
        child: SelectionContainer.disabled(
          child: Text(n?.toString() ?? '', style: TextStyle(color: _tertiary(context))),
        ),
      );
}

/// What an empty line shows, so that it can be selected (and copied as nothing).
const _emptyLine = '\u200B';

/// One line of a selectable list: copying puts a newline after it when the
/// selection runs past its end (Flutter joins the lines with nothing).
class _LineSelection extends StatefulWidget {
  const _LineSelection({required this.child});
  final Widget child;

  @override
  State<_LineSelection> createState() => _LineSelectionState();
}

class _LineSelectionState extends State<_LineSelection> {
  final _delegate = _LineSelectionDelegate();

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectionContainer(delegate: _delegate, child: widget.child);
}

class _LineSelectionDelegate extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    final range = getSelection();
    if (content == null || range == null) return content;
    final text = content.plainText.replaceAll(_emptyLine, '');
    final reachesEnd = range.startOffset != range.endOffset && max(range.startOffset, range.endOffset) == contentLength;
    return SelectedContent(plainText: reachesEnd ? '$text\n' : text);
  }
}

/// Diagonal stripes, for the blank side of a split row.
class _Hatch extends CustomPainter {
  const _Hatch(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var x = -size.height; x < size.width; x += 12) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Hatch old) => old.color != color;
}

/// Unified: one column, long lines wrap.
class UnifiedDiff extends StatelessWidget {
  const UnifiedDiff({super.key, required this.rows, required this.action});
  final List<UnifiedRow> rows;
  final HunkSide? action;

  /// Every row (lazy, like `SplitDiff`).
  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: ListView.builder(
        itemCount: rows.length,
        itemBuilder: (context, i) => switch (rows[i]) {
          UnifiedHeader(:final index, :final text) => HunkHeader(index: index, text: text, action: action),
          UnifiedLine(:final line) => CodeLine(
              number: line.newLineno,
              text: line.content,
              spans: line.spans,
              kind: line.kind,
              oldNumber: line.oldLineno,
              unified: true,
            ),
        },
      ),
    );
  }
}

// MARK: - Editor

/// The working-tree file as editable text (`AppModel.editorText`).
class EditorView extends StatelessWidget {
  const EditorView({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final saving = AppScope.select(context, (m) => m.snap.edit?.saving == true);
    return Padding(
      padding: const EdgeInsets.all(6),
      child: TextField(
        controller: model.editorText,
        enabled: !saving,
        expands: true,
        maxLines: null,
        minLines: null,
        textAlignVertical: TextAlignVertical.top,
        keyboardType: TextInputType.multiline,
        autocorrect: false,
        enableSuggestions: false,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
        style: mono(context),
        decoration: const InputDecoration(
          border: InputBorder.none,
          isCollapsed: true,
          contentPadding: EdgeInsets.all(4),
        ),
        onChanged: (_) => model.editorChanged(),
      ),
    );
  }
}

// MARK: - Images

/// An image's old and new versions side by side, framed red / green.
class ImageDiffView extends StatelessWidget {
  const ImageDiffView({super.key, required this.image, required this.decoded});
  final FfiImageDiff image;
  final DecodedImages decoded;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: _side(context, tr('Old'), image.old, decoded.old,
                missing: tr('New file — no previous version'), frame: Palette.remove),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _side(context, tr('New'), image.new_, decoded.neu,
                missing: tr('Deleted in this version'), frame: Palette.add),
          ),
        ]),
      );

  Widget _side(BuildContext context, String label, FfiImageVersion? version, ImageProvider? provider,
      {required String missing, required Color frame}) {
    Widget cannot() =>
        Center(child: Text(tr("Can't preview this image"), style: TextStyle(color: secondary(context))));
    final w = version?.width, h = version?.height;
    final Widget content;
    if (version == null) {
      content = Center(child: Text(missing, style: TextStyle(color: secondary(context))));
    } else if (image.kind == FfiImageKind.svg) {
      content = Padding(
        padding: const EdgeInsets.all(12),
        child: SvgPicture.memory(
          version.data,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => cannot(),
        ),
      );
    } else if (provider != null) {
      content = Padding(
        padding: const EdgeInsets.all(12),
        child: Image(
          image: provider,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => cannot(),
        ),
      );
    } else {
      content = cannot();
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        if (version != null) ...[
          const SizedBox(width: 8),
          Text(
            '${w != null && h != null ? '$w × $h · ' : ''}${Fmt.bytes(version.data.length)}',
            style: TextStyle(fontSize: 11, color: secondary(context)),
          ),
        ],
      ]),
      const SizedBox(height: 8),
      Expanded(
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: secondary(context).withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: frame.withValues(alpha: 0.6), width: 2),
          ),
          child: content,
        ),
      ),
    ]);
  }
}

// MARK: - Conflicts

/// A conflicted file: its text with each conflict as a block to resolve
/// (ours / theirs / both), or whole-file picks when it can't be merged by text.
class ConflictView extends StatelessWidget {
  const ConflictView({super.key, required this.file});
  final FfiConflictFile file;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final blocks = _numbered();
    Widget button(String label, VoidCallback onPressed, {IconData? icon, bool filled = false}) =>
        ChromeButton(label: label, icon: icon, filled: filled, height: 28, fontSize: 12, onPressed: onPressed);
    final header = <Widget>[
      const _BackButton(),
      // One flexible group (see `DiffHeader`): the buttons stay on the edge.
      Expanded(
        child: Row(children: [
          Flexible(child: PathLabel(file.path)),
          const SizedBox(width: 10),
          Pill(text: _countLabel, color: !file.wholeFileOnly && file.conflictCount == 0 ? Palette.add : Palette.remove),
        ]),
      ),
      if (!file.wholeFileOnly)
        button(tr('Edit'), icon: Icons.edit_outlined, () => model.send(const FfiCommand.startEdit())),
      button(file.hasOurs ? tr('Take ours') : tr('Take ours (delete)'),
          () => model.send(FfiCommand.resolveFile(path: file.path, pick: FfiPick.ours))),
      button(file.hasTheirs ? tr('Take theirs') : tr('Take theirs (delete)'),
          () => model.send(FfiCommand.resolveFile(path: file.path, pick: FfiPick.theirs))),
      if (!file.wholeFileOnly && file.conflictCount == 0)
        button(tr('Mark resolved'), filled: true,
            () => model.send(FfiCommand.markResolved(path: file.path))),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HeaderBar(children: header),
      const Divider(height: 1),
      Expanded(
        child: file.wholeFileOnly
            ? Unavailable(icon: Icons.swap_horiz, title: tr('Pick a whole version'), detail: _wholeFileDetail)
            : SelectionArea(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: blocks.length,
                  itemBuilder: (context, i) {
                    final item = blocks[i];
                    return switch (item.region) {
                      FfiRegion_Common(:final text) =>
                        _CommonText(key: ValueKey(i), text: text, firstLine: item.line),
                      FfiRegion_Conflict(
                        :final oursLabel,
                        :final theirsLabel,
                        :final ours,
                        :final base,
                        :final theirs
                      ) =>
                        _ConflictBlock(
                          path: file.path,
                          index: item.block,
                          total: file.conflictCount,
                          line: item.line,
                          oursLabel: oursLabel,
                          theirsLabel: theirsLabel,
                          ours: ours,
                          base: base,
                          theirs: theirs,
                        ),
                    };
                  },
                ),
              ),
      ),
    ]);
  }

  String get _countLabel {
    if (file.wholeFileOnly) return tr('whole-file conflict');
    return switch (file.conflictCount) {
      0 => tr('no conflict markers left'),
      1 => tr('1 conflict'),
      final n => tr('%u conflicts', [n]),
    };
  }

  String get _wholeFileDetail => switch ((file.hasOurs, file.hasTheirs)) {
        (true, false) => tr('The incoming side deleted this file; your side changed it.'),
        (false, true) => tr('Your side deleted this file; the incoming side changed it.'),
        _ => tr("This file isn't text — pick the version to keep."),
      };

  /// Each region with its first line on disk (markers included) and block index.
  List<({FfiRegion region, int line, int block})> _numbered() {
    final out = <({FfiRegion region, int line, int block})>[];
    var line = 1, block = 0;
    for (final region in file.regions) {
      out.add((region: region, line: line, block: block));
      switch (region) {
        case FfiRegion_Common(:final text):
          line += _lineCount(text);
        case FfiRegion_Conflict(:final ours, :final base, :final theirs):
          line += 3 + _lineCount(ours) + _lineCount(theirs) + (base == null ? 0 : 1 + _lineCount(base));
          block += 1;
      }
    }
    return out;
  }
}

/// The lines of `s`, without the empty one after a trailing newline.
List<String> _lines(String s) {
  if (s.isEmpty) return const [];
  final parts = s.split('\n');
  if (s.endsWith('\n')) parts.removeLast();
  return parts;
}

int _lineCount(String s) => _lines(s).length;

/// Unchanged text between conflicts; long runs are folded.
class _CommonText extends StatefulWidget {
  const _CommonText({super.key, required this.text, required this.firstLine});
  final String text;
  final int firstLine;

  @override
  State<_CommonText> createState() => _CommonTextState();
}

class _CommonTextState extends State<_CommonText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final lines = _lines(widget.text);
    final fold = lines.length > 8 && !_expanded;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < lines.length; i++)
        if (!fold || i < 3 || i >= lines.length - 3)
          _codeLine(context, widget.firstLine + i, lines[i])
        else if (i == 3)
          Padding(
            padding: const EdgeInsets.only(left: 56, top: 2, bottom: 2),
            child: Pressable(
              onTap: () => setState(() => _expanded = true),
              radius: 3,
              behavior: HitTestBehavior.deferToChild,
              child: Text(tr('⋯ %lld unchanged lines', [lines.length - 6]),
                  style: TextStyle(fontSize: 11, color: accent(context))),
            ),
          ),
    ]);
  }

  Widget _codeLine(BuildContext context, int n, String s) => DefaultTextStyle.merge(
        style: mono(context),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 44,
            child: SelectionContainer.disabled(
              child: Text('$n', textAlign: TextAlign.right, style: TextStyle(color: _tertiary(context))),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(s)),
        ]),
      );
}

/// One conflict: ours and theirs side by side, with per-block picks.
class _ConflictBlock extends StatelessWidget {
  const _ConflictBlock({
    required this.path,
    required this.index,
    required this.total,
    required this.line,
    required this.oursLabel,
    required this.theirsLabel,
    required this.ours,
    required this.base,
    required this.theirs,
  });

  final String path;
  final int index;
  final int total;
  final int line;
  final String oursLabel;
  final String theirsLabel;
  final String ours;
  final String? base;
  final String theirs;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    void resolve(FfiPick pick) => model.send(FfiCommand.resolveBlock(path: path, block: index, pick: pick));
    Widget pick(String label, FfiPick pick) =>
        ChromeButton(label: label, height: 24, fontSize: 11.5, onPressed: () => resolve(pick));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Palette.warn.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Palette.warn.withValues(alpha: 0.4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(tr('Conflict %u of %u · line %lld', [index + 1, total, line]),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
            ),
            pick(tr('Take ours'), FfiPick.ours),
            const SizedBox(width: 6),
            pick(tr('Take theirs'), FfiPick.theirs),
            const SizedBox(width: 6),
            pick(tr('Take both'), FfiPick.both),
          ]),
          const SizedBox(height: 6),
          // diff3 order: ours, the common ancestor (when the merge kept
          // it), theirs.
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _side(context, tr('ours · %@', [oursLabel]), ours, Palette.rename)),
            if (base case final base?) ...[
              const SizedBox(width: 8),
              Expanded(child: _side(context, tr('base'), base, secondary(context))),
            ],
            const SizedBox(width: 8),
            Expanded(child: _side(context, tr('theirs · %@', [theirsLabel]), theirs, Palette.add)),
          ]),
        ]),
      ),
    );
  }

  Widget _side(BuildContext context, String label, String body, Color tint) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11, color: tint)),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            body.isEmpty ? tr('(nothing)') : body,
            style: mono(context,
                color: body.isEmpty ? _tertiary(context) : Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ]);
}
