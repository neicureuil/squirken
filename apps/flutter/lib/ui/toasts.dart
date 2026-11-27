/// The notices, stacked bottom-right. A toast
/// slides in from the edge and fades out while the stack closes the gap; one
/// the model dropped stays here for the time of its exit.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../model/scope.dart';
import '../model/ui_types.dart';
import '../l10n/l10n.dart';
import '../theme.dart';

class Toasts extends StatefulWidget {
  const Toasts({super.key});

  @override
  State<Toasts> createState() => _ToastsState();
}

class _ToastsState extends State<Toasts> {
  /// What is on screen: the model's toasts, plus the ones still leaving.
  final List<Toast> _shown = [];
  final Set<int> _leaving = {};

  void _gone(int id) {
    if (!mounted) return;
    setState(() {
      _shown.removeWhere((t) => t.id == id);
      _leaving.remove(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    // Only the toasts (copied: the model's list is mutated in place).
    AppScope.select(context, (m) => [for (final t in m.toasts) t.id]);
    final live = {for (final t in model.toasts) t.id};
    for (final t in _shown) {
      if (!live.contains(t.id)) _leaving.add(t.id);
    }
    for (final t in model.toasts) {
      if (!_shown.any((s) => s.id == t.id)) _shown.add(t);
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final toast in _shown)
            _ToastItem(
              key: ValueKey(toast.id),
              toast: toast,
              leaving: _leaving.contains(toast.id),
              onGone: () => _gone(toast.id),
              onDismiss: () => model.dismissToast(toast.id),
            ),
        ],
      ),
    );
  }
}

class _ToastItem extends StatefulWidget {
  const _ToastItem({
    super.key,
    required this.toast,
    required this.leaving,
    required this.onGone,
    required this.onDismiss,
  });

  final Toast toast;
  final bool leaving;
  final VoidCallback onGone;
  final VoidCallback onDismiss;

  @override
  State<_ToastItem> createState() => _ToastItemState();
}

class _ToastItemState extends State<_ToastItem> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _animation;
  bool _entered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: Motion.medium)
      ..addStatusListener((status) {
        // Deferred: with motion reduced this fires while the stack builds.
        if (status == AnimationStatus.dismissed) Future.microtask(widget.onGone);
      });
    _animation = CurvedAnimation(parent: _controller, curve: Motion.enter, reverseCurve: Motion.exit);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final duration = Motion.of(context);
    _controller.duration = duration;
    _controller.reverseDuration = duration;
    if (!_entered) {
      _entered = true;
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(_ToastItem old) {
    super.didUpdateWidget(old);
    if (widget.leaving && !old.leaving) _controller.reverse();
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final toast = widget.toast;
    final card = Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        elevation: 6,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              toast.kind == FfiNoticeKind.error ? Icons.warning_rounded : Icons.check_circle,
              size: 17,
              color: switch (toast.kind) {
                FfiNoticeKind.error => Palette.remove,
                FfiNoticeKind.success => Palette.add,
                FfiNoticeKind.info => accent(context),
              },
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: SelectableText(toast.text, style: const TextStyle(fontSize: 13)),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: tr('Dismiss'),
              child: InkWell(
                onTap: widget.onDismiss,
                borderRadius: BorderRadius.circular(4),
                child: Icon(Icons.close, size: 14, color: secondary(context)),
              ),
            ),
          ]),
        ),
      ),
    );
    // The slot's height follows the animation without a clip (which would
    // cut the shadow): the card is still transparent while it overflows.
    return IgnorePointer(
      ignoring: widget.leaving,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) => Align(
          alignment: Alignment.topRight,
          widthFactor: 1,
          heightFactor: _animation.value,
          child: child,
        ),
        child: FadeTransition(
          opacity: _animation,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.12, 0), end: Offset.zero).animate(_animation),
            child: card,
          ),
        ),
      ),
    );
  }
}
