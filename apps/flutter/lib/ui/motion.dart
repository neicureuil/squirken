/// The app's transitions, built on the `Motion` tokens of `theme.dart`:
/// `Presence` (something that animates in and out instead of popping),
/// `Collapse` (a foldable block of rows), `Chevron` (a disclosure arrow that
/// turns) and `ViewSwitcher` (a cross-fade between two full-size views).
library;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Shows `builder(value)` while `value` is non-null, and keeps the last value
/// on screen for the time of the exit animation once it becomes null — so an
/// overlay or a panel leaves as smoothly as it came. `animation` runs 0 → 1
/// on the way in and back on the way out; the content ignores the pointer
/// while it is leaving. Nothing is built once it is gone.
class Presence<T extends Object> extends StatefulWidget {
  const Presence({super.key, required this.value, required this.builder, this.duration = Motion.medium});

  final T? value;
  final Widget Function(BuildContext context, T value, Animation<double> animation) builder;
  final Duration duration;

  @override
  State<Presence<T>> createState() => _PresenceState<T>();
}

class _PresenceState<T extends Object> extends State<Presence<T>> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _animation;
  T? _last;

  @override
  void initState() {
    super.initState();
    _last = widget.value;
    // Already there on the first frame: no entrance.
    _controller = AnimationController(vsync: this, duration: widget.duration, value: widget.value != null ? 1 : 0)
      ..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && mounted) setState(() => _last = null);
      });
    _animation = CurvedAnimation(parent: _controller, curve: Motion.enter, reverseCurve: Motion.exit);
  }

  @override
  void didUpdateWidget(Presence<T> old) {
    super.didUpdateWidget(old);
    final value = widget.value;
    if (value != null) _last = value;
    if ((value != null) == (old.value != null)) return;
    final duration = Motion.of(context, widget.duration);
    _controller.duration = duration;
    _controller.reverseDuration = duration;
    if (value != null) {
      _controller.forward();
    } else {
      _controller.reverse();
      // With motion reduced it is already over — and a controller that has
      // never run doesn't report that to its status listeners.
      if (_controller.isDismissed) _last = null;
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value ?? _last;
    if (value == null) return const SizedBox.shrink();
    return IgnorePointer(
      ignoring: widget.value == null,
      child: widget.builder(context, value, _animation),
    );
  }
}

/// A block of rows that unfolds and folds (height + fade). The rows are only
/// built while it is open or closing.
class Collapse extends StatelessWidget {
  const Collapse({super.key, required this.open, required this.builder});

  final bool open;
  final List<Widget> Function() builder;

  @override
  Widget build(BuildContext context) => Presence<bool>(
        value: open ? true : null,
        builder: (context, _, animation) => SizeTransition(
          sizeFactor: animation,
          alignment: Alignment.topCenter,
          child: FadeTransition(
            opacity: animation,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: builder()),
          ),
        ),
      );
}

/// A disclosure arrow: points right when closed, turns down when open.
class Chevron extends StatelessWidget {
  const Chevron({super.key, required this.expanded, required this.color, this.size = 14});

  final bool expanded;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
        turns: expanded ? 0.25 : 0,
        duration: Motion.of(context, Motion.fast),
        curve: Motion.enter,
        child: Icon(Icons.chevron_right, size: size, color: color),
      );
}

/// Cross-fades between full-size views: give each `child` a distinct key.
/// With `slide`, the incoming view also drifts in from that side (a fraction
/// of its width; negative = from the left) — a pushed / popped screen.
class ViewSwitcher extends StatelessWidget {
  const ViewSwitcher({super.key, required this.child, this.duration = Motion.medium, this.slide});

  final Widget child;
  final Duration duration;
  final double Function(Widget child)? slide;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: AnimatedSwitcher(
          duration: Motion.of(context, duration),
          switchInCurve: Motion.enter,
          switchOutCurve: Motion.exit,
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          transitionBuilder: (child, animation) {
            final dx = slide?.call(child) ?? 0;
            final fade = FadeTransition(opacity: animation, child: child);
            if (dx == 0) return fade;
            return SlideTransition(
              position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(animation),
              child: fade,
            );
          },
          child: child,
        ),
      );
}
