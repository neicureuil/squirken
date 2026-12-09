/// `Picker`: a choice among options, drawn by hand instead of Material's
/// dropdown — a field showing the choice (the modals' field look, or a
/// quiet one in a header bar) that opens a panel under it in the menus'
/// style, with a search line once the list is long.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import 'pressable.dart';

class Picker<T> extends StatefulWidget {
  const Picker({
    super.key,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
    this.quiet = false,
  });

  final T value;
  final List<T> options;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  /// Without the field's fill and border (a header bar's filter).
  final bool quiet;

  @override
  State<Picker<T>> createState() => _PickerState<T>();
}

class _PickerState<T> extends State<Picker<T>> {
  bool _open = false;
  bool _hovered = false;

  Future<void> _show() async {
    final box = context.findRenderObject()! as RenderBox;
    final navigator = Navigator.of(context);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final anchor = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    setState(() => _open = true);
    final picked = await navigator.push(_PickerRoute(
      anchor: anchor,
      labels: [for (final o in widget.options) widget.labelOf(o)],
      selected: widget.options.indexOf(widget.value),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ));
    if (!mounted) return;
    setState(() => _open = false);
    if (picked != null) widget.onChanged(widget.options[picked]);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = widget.options.isNotEmpty;
    final label = widget.options.contains(widget.value) ? widget.labelOf(widget.value) : '';
    final BoxDecoration decoration;
    final EdgeInsets padding;
    if (widget.quiet) {
      decoration = BoxDecoration(
        color: _open || _hovered ? hoverColor(context) : null,
        borderRadius: BorderRadius.circular(6),
      );
      padding = const EdgeInsets.fromLTRB(8, 5, 6, 5);
    } else {
      decoration = BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _open ? accent(context) : scheme.outlineVariant, width: _open ? 1.6 : 1),
      );
      padding = EdgeInsets.fromLTRB(_open ? 11.4 : 12, _open ? 10.4 : 11, 8, _open ? 10.4 : 11);
    }
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Pressable(
        onTap: enabled ? _show : null,
        radius: widget.quiet ? 6 : 8,
        child: Container(
          decoration: decoration,
          padding: padding,
          child: Row(children: [
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: widget.quiet ? 12.5 : 13, color: scheme.onSurface)),
            ),
            const SizedBox(width: 6),
            Icon(Icons.unfold_more, size: 15, color: faintText(context)),
          ]),
        ),
      ),
    );
  }
}

/// Lists past this length get a search line.
const _searchFrom = 8;
const _rowHeight = 28.0;
const _maxPanelHeight = 340.0;

/// The panel, as a route: pops the index of the option picked (null: dismissed).
class _PickerRoute extends PopupRoute<int> {
  _PickerRoute({required this.anchor, required this.labels, required this.selected, required this.barrierLabel});

  final Rect anchor;
  final List<String> labels;
  final int selected;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 140);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> _, Widget child) =>
      FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Motion.enter), child: child);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> _) {
    final screen = MediaQuery.sizeOf(context);
    final below = screen.height - anchor.bottom - 12;
    final above = anchor.top - 12;
    final up = below < 200 && above > below;
    final width = math.max(anchor.width, 220.0);
    final left = math.min(anchor.left, screen.width - width - 8);
    return Stack(children: [
      Positioned(
        left: math.max(left, 8),
        width: width,
        top: up ? null : anchor.bottom + 4,
        bottom: up ? screen.height - anchor.top + 4 : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: math.min(_maxPanelHeight, up ? above : below)),
          child: _PickerPanel(labels: labels, selected: selected),
        ),
      ),
    ]);
  }
}

class _PickerPanel extends StatefulWidget {
  const _PickerPanel({required this.labels, required this.selected});
  final List<String> labels;
  final int selected;

  @override
  State<_PickerPanel> createState() => _PickerPanelState();
}

class _PickerPanelState extends State<_PickerPanel> {
  final _query = TextEditingController();
  late final _scroll = ScrollController(
      initialScrollOffset: math.max(0, (widget.selected - 3) * _rowHeight));

  /// Indices (into `labels`) of the options matching the query.
  late List<int> _matches = _filter();

  /// Position in `_matches` lit by the pointer or the arrows.
  late int _lit = math.max(0, widget.selected);

  bool get _searchable => widget.labels.length > _searchFrom;

  List<int> _filter() {
    final words = _query.text.toLowerCase().split(' ').where((w) => w.isNotEmpty).toList();
    return [
      for (var i = 0; i < widget.labels.length; i++)
        if (words.every(widget.labels[i].toLowerCase().contains)) i,
    ];
  }

  void _search() => setState(() {
        _matches = _filter();
        _lit = 0;
        if (_scroll.hasClients) _scroll.jumpTo(0);
      });

  void _move(int by) {
    if (_matches.isEmpty) return;
    setState(() => _lit = (_lit + by).clamp(0, _matches.length - 1));
    if (!_scroll.hasClients) return;
    final top = _lit * _rowHeight;
    final view = _scroll.position.viewportDimension;
    if (top < _scroll.offset) _scroll.jumpTo(top);
    if (top + _rowHeight > _scroll.offset + view) _scroll.jumpTo(top + _rowHeight - view);
  }

  void _pick() {
    if (_lit < _matches.length) Navigator.pop(context, _matches[_lit]);
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _move(1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _move(-1);
    } else if (key == LogicalKeyboardKey.escape) {
      Navigator.pop(context);
    } else if (!_searchable && (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter)) {
      _pick();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final menu = Theme.of(context).popupMenuTheme;
    return Material(
      color: menu.color,
      elevation: menu.elevation ?? 8,
      shadowColor: menu.shadowColor,
      shape: menu.shape,
      clipBehavior: Clip.antiAlias,
      child: Focus(
        autofocus: !_searchable,
        onKeyEvent: _key,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_searchable) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              child: Row(children: [
                Icon(Icons.search, size: 15, color: faintText(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _query,
                    autofocus: true,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration.collapsed(
                      hintText: tr('Search…'),
                      hintStyle: TextStyle(fontSize: 13, color: faintText(context)),
                    ),
                    onChanged: (_) => _search(),
                    onSubmitted: (_) => _pick(),
                  ),
                ),
              ]),
            ),
            Container(height: 1, color: separator(context)),
          ],
          if (_matches.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(tr('No match'), style: TextStyle(fontSize: 13, color: secondary(context))),
            )
          else
            Flexible(
              child: ListView.builder(
                controller: _scroll,
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 5),
                itemExtent: _rowHeight,
                itemCount: _matches.length,
                itemBuilder: (context, i) => _row(context, i),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, int i) {
    final index = _matches[i];
    final color = Theme.of(context).colorScheme.onSurface;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _lit = i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.pop(context, index),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: i == _lit ? hoverColor(context) : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(children: [
            SizedBox(
              width: 20,
              child: index == widget.selected ? Icon(Icons.check, size: 14, color: color) : null,
            ),
            Expanded(
              child: Text(widget.labels[index],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: color)),
            ),
          ]),
        ),
      ),
    );
  }
}
