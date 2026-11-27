/// The app's own clickable surfaces (rows, small icon buttons, checkboxes,
/// segments) are drawn by hand rather than with Material buttons. `Pressable`
/// gives them what a button has: Tab focus with a visible ring, Return /
/// Space to activate, the click cursor and button semantics (checked /
/// selected states included).
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onSecondaryTapDown,
    this.label,
    this.checked,
    this.mixed = false,
    this.selected,
    this.focusRing = true,
    this.radius = 6,
    this.onHighlight,
    this.behavior = HitTestBehavior.opaque,
    this.mouseCursor = SystemMouseCursors.click,
  });

  final Widget child;

  /// A click, Return or Space (null: disabled — not focusable).
  final VoidCallback? onTap;
  final GestureTapDownCallback? onSecondaryTapDown;

  /// What a screen reader says, for a child without text (an icon, a drawn
  /// glyph); text inside reads as the label already.
  final String? label;

  /// A checkbox: its state (null: not a checkbox). `mixed`: partly checked.
  final bool? checked;
  final bool mixed;

  /// A row or segment that is the current one.
  final bool? selected;

  /// Draws the keyboard focus ring (off when the widget shows focus itself,
  /// through `onHighlight`).
  final bool focusRing;
  final double radius;

  /// Called when the keyboard focus highlight comes and goes.
  final ValueChanged<bool>? onHighlight;
  final HitTestBehavior behavior;
  final MouseCursor mouseCursor;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _focused = false;

  static const _keys = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    Widget child = GestureDetector(
      behavior: widget.behavior,
      onTap: widget.onTap,
      onSecondaryTapDown: widget.onSecondaryTapDown,
      child: widget.child,
    );
    if (widget.focusRing) {
      child = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: accent(context).withValues(alpha: _focused ? 0.9 : 0), width: 1.5),
        ),
        child: child,
      );
    }
    // A node of its own: the text inside reads as its label, and a pressable
    // nested in it (a row's checkbox) stays a separate control.
    return Semantics(
        container: true,
        button: widget.checked == null,
        enabled: enabled,
        checked: widget.checked,
        mixed: widget.mixed ? true : null,
        selected: widget.selected,
        label: widget.label,
        child: FocusableActionDetector(
          enabled: enabled,
          mouseCursor: enabled ? widget.mouseCursor : MouseCursor.defer,
          shortcuts: _keys,
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
              widget.onTap?.call();
              return null;
            }),
          },
          onShowFocusHighlight: (on) {
            if (on == _focused) return;
            setState(() => _focused = on);
            widget.onHighlight?.call(on);
          },
          child: child,
        ),
    );
  }
}
