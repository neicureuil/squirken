/// The window: sidebar (workspace, repositories, refs) · center (overview, or
/// the graph / a pushed diff) · inspector (selected commit, or staging +
/// composer), with the toolbar on top, toasts bottom-right and the palette,
/// sheets and confirmations as overlays.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../bridge.dart';
import '../core_text.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'actions_view.dart';
import 'command_palette.dart';
import 'files_view.dart';
import 'inspector.dart';
import 'keys.dart';
import 'motion.dart';
import 'overview.dart';
import 'pulls_view.dart';
import 'repo_view.dart';
import 'sheets.dart';
import 'sidebar.dart';
import 'toasts.dart';
import 'workspace_rail.dart';

class RootView extends StatelessWidget {
  const RootView({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (repoScreen, view, inspectorShown, paletteOpen, sheet, confirm) = AppScope.select(
      context,
      (m) => (
        m.view != FfiView.overview && m.snap.repo != null,
        m.view,
        m.inspectorShown,
        m.paletteOpen,
        m.sheet,
        m.confirm,
      ),
    );
    final prefs = model.prefs;
    final scheme = Theme.of(context).colorScheme;

    return _Shortcuts(
      child: Scaffold(
        backgroundColor: scheme.surface,
        body: Stack(children: [
          Row(children: [
            const WorkspaceRail(),
            // The column widths follow a divider drag locally; the prefs
            // take them (and save) once the drag ends.
            Resizable(
              width: prefs.sidebarWidth,
              min: 210,
              max: 380,
              dividerAfter: true,
              onEnd: (w) => prefs
                ..sidebarWidth = w
                ..saveWidths(),
              child: ColoredBox(color: scheme.surfaceContainerLow, child: const Sidebar()),
            ),
            Expanded(
              child: Column(children: [
                const RepoToolbar(),
                const Divider(),
                Expanded(
                  child: ViewSwitcher(
                    duration: Motion.fast,
                    child: !repoScreen
                        ? const OverviewView(key: ValueKey('overview'))
                        : switch (view) {
                            FfiView.files => const FilesView(key: ValueKey('files')),
                            FfiView.pullRequests => const PullsView(key: ValueKey('pulls')),
                            FfiView.actions => const ActionsView(key: ValueKey('actions')),
                            _ => const RepoView(key: ValueKey('repo')),
                          },
                  ),
                ),
              ]),
            ),
            // The inspector slides in from the trailing edge.
            Presence<bool>(
              value: repoScreen && !model.graphHidden && inspectorShown ? true : null,
              builder: (context, _, animation) => SizeTransition(
                sizeFactor: animation,
                axis: Axis.horizontal,
                alignment: Alignment.centerLeft,
                child: Resizable(
                  width: prefs.inspectorWidth,
                  min: 290,
                  max: 600,
                  dividerAfter: false,
                  onEnd: (w) => prefs
                    ..inspectorWidth = w
                    ..saveWidths(),
                  child: ColoredBox(color: scheme.surface, child: const InspectorView()),
                ),
              ),
            ),
          ]),
          const Positioned(right: 0, bottom: 0, child: Toasts()),
          Positioned.fill(
            child: Presence<bool>(
              value: paletteOpen ? true : null,
              duration: Motion.fast,
              builder: (context, _, animation) => CommandPaletteView(animation: animation),
            ),
          ),
          Positioned.fill(
            child: Presence<Sheet>(
              value: sheet,
              builder: (context, sheet, animation) => _Modal(
                animation: animation,
                onDismiss: () => _dismissSheet(model),
                child: SheetHost(sheet: sheet),
              ),
            ),
          ),
          Positioned.fill(
            child: Presence<Confirm>(
              value: confirm,
              builder: (context, confirm, animation) => _Modal(
                animation: animation,
                onDismiss: () => dismissConfirm(model),
                child: ConfirmHost(confirm: confirm),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  static void _dismissSheet(AppModel model) {
    // Closing the credentials prompt cancels the paused transport; closing
    // the rebase editor drops the plan.
    switch (model.sheet) {
      case CredentialsSheet():
        model.cancelCredentials();
      case RebaseSheet():
        model.send(const FfiCommand.cancelRebase());
        model.openSheet(null);
      default:
        model.openSheet(null);
    }
  }
}

/// App-wide keyboard shortcuts (⌘ on macOS, Ctrl elsewhere; ⌥ / Alt + ↑↓
/// steps through the diff's files), and the list keys of `keys.dart` while
/// no field has the focus.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    SingleActivator key(LogicalKeyboardKey k, {bool shift = false, bool alt = false}) =>
        SingleActivator(k, meta: mac, control: !mac, shift: shift, alt: alt);
    const digits = [
      LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5, LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7, LogicalKeyboardKey.digit8, LogicalKeyboardKey.digit9,
    ];
    return CallbackShortcuts(
      bindings: {
        key(LogicalKeyboardKey.keyK): () => model.togglePalette(),
        key(LogicalKeyboardKey.keyP): model.toggleRepositoryPalette,
        for (final (i, digit) in digits.indexed)
          key(digit, alt: true): () {
            // Off macOS Ctrl+Alt is AltGr, which types characters in a field.
            if (!textFieldFocused() && i < model.snap.workspaces.length) model.enterWorkspace(i);
          },
        key(LogicalKeyboardKey.keyR): model.refresh,
        key(LogicalKeyboardKey.keyO): model.pickRepository,
        key(LogicalKeyboardKey.keyO, shift: true): () => model.openSheet(const CloneSheet()),
        key(LogicalKeyboardKey.keyS): model.saveEdit,
        key(LogicalKeyboardKey.digit1): () => model.setView(FfiView.overview),
        key(LogicalKeyboardKey.digit2): () => model.setView(FfiView.history),
        key(LogicalKeyboardKey.digit3): () => model.setView(FfiView.changes),
        key(LogicalKeyboardKey.digit4): () => model.setView(FfiView.files),
        key(LogicalKeyboardKey.digit5): () => model.setView(FfiView.pullRequests),
        key(LogicalKeyboardKey.digit6): () => model.setView(FfiView.actions),
        key(LogicalKeyboardKey.comma): () => model.openSettings(SettingsTab.general),
        key(LogicalKeyboardKey.keyF): model.openFind,
        key(LogicalKeyboardKey.keyF, shift: true): () => _remote(model, const FfiCommand.fetch()),
        key(LogicalKeyboardKey.arrowDown, shift: true): () => _remote(model, const FfiCommand.pull()),
        key(LogicalKeyboardKey.arrowUp, shift: true): () => _remote(model, const FfiCommand.push()),
        key(LogicalKeyboardKey.keyB, shift: true): () {
          if (_onRepo(model)) model.openSheet(const NewBranchSheet());
        },
        key(LogicalKeyboardKey.keyS, shift: true): () {
          if (_onRepo(model) && model.changeCount > 0) model.openSheet(const NewStashSheet());
        },
        key(LogicalKeyboardKey.keyC, shift: true): () {
          if (_onRepo(model)) model.focusComposer();
        },
        const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () => _stepDiff(model, -1),
        const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () => _stepDiff(model, 1),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (model.confirm != null) {
            dismissConfirm(model);
          } else if (model.sheet != null) {
            RootView._dismissSheet(model);
          } else {
            model.escape();
          }
        },
      },
      child: Focus(
        focusNode: model.keyFocus,
        autofocus: true,
        onKeyEvent: (_, event) => handleListKey(model, event),
        child: child,
      ),
    );
  }

  /// A repository is open and nothing modal is over it.
  static bool _onRepo(AppModel model) => model.snap.repo != null && model.sheet == null && model.confirm == null;

  /// Fetch / pull / push the open repository, unless a transfer is running
  /// — and never from a text field (the keys there edit the text).
  static void _remote(AppModel model, FfiCommand command) {
    if (!textFieldFocused()) startTransfer(model, command);
  }

  /// ⌥↑ / ⌥↓ (Alt off macOS): the previous / next file of the diff on
  /// screen — not while editing it or while an overlay is up.
  static void _stepDiff(AppModel model, int delta) {
    if (!model.diffFocus || model.snap.edit != null || model.sheet != null || model.confirm != null) return;
    model.showAdjacentDiff(delta);
  }
}

/// A side column of `width` with its draggable divider (after it, or
/// before it for a trailing column). The width follows the drag here; the
/// final one goes to `onEnd`.
class Resizable extends StatefulWidget {
  const Resizable({
    super.key,
    required this.width,
    required this.min,
    required this.max,
    required this.dividerAfter,
    required this.onEnd,
    required this.child,
  });
  final double width;
  final double min;
  final double max;
  final bool dividerAfter;
  final ValueChanged<double> onEnd;
  final Widget child;

  @override
  State<Resizable> createState() => _ResizableState();
}

class _ResizableState extends State<Resizable> {
  late double _width = widget.width;

  @override
  void didUpdateWidget(Resizable old) {
    super.didUpdateWidget(old);
    if (old.width != widget.width) _width = widget.width;
  }

  @override
  Widget build(BuildContext context) {
    final divider = _Divider(
      onDrag: (dx) => setState(() {
        _width = (_width + (widget.dividerAfter ? dx : -dx)).clamp(widget.min, widget.max);
      }),
      onEnd: () => widget.onEnd(_width),
    );
    final column = SizedBox(width: _width, child: widget.child);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: widget.dividerAfter ? [column, divider] : [divider, column],
    );
  }
}

/// A draggable column divider.
class _Divider extends StatelessWidget {
  const _Divider({required this.onDrag, required this.onEnd});
  final ValueChanged<double> onDrag;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
          onHorizontalDragEnd: (_) => onEnd(),
          child: SizedBox(
            width: 5,
            child: Center(child: VerticalDivider(width: 1, color: separator(context))),
          ),
        ),
      );
}

/// A centered card over a dimmed barrier; clicking the barrier dismisses.
/// `animation` (a `Presence`) fades the barrier and lets the card fade and
/// settle into place.
class _Modal extends StatelessWidget {
  const _Modal({required this.child, required this.onDismiss, required this.animation});
  final Widget child;
  final VoidCallback onDismiss;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) => Stack(children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: animation,
              child: GestureDetector(
                onTap: onDismiss,
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.32)),
              ),
            ),
          ),
          Center(
            child: _Settle(
              animation: animation,
              child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(color: Color(0x33000000), blurRadius: 40, offset: Offset(0, 16)),
                  BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1)),
                ],
              ),
              child: Material(
                // A notch above the window in dark mode, so the card stands
                // out from the dimmed app behind it.
                color: Theme.of(context).brightness == Brightness.dark
                    ? Theme.of(context).colorScheme.surfaceContainer
                    : Theme.of(context).colorScheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
            ),
            ),
          ),
        ]);
}

/// A card's entrance: it fades in while growing the last few percent.
class _Settle extends StatelessWidget {
  const _Settle({required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(animation), child: child),
      );
}

/// The toolbar (48px, on the content surface). On the repo screen: the
/// command palette as a search line, activity, then the remote ops and
/// nothing else (three quiet buttons; Pull / Push carry the behind / ahead counts,
/// and Push takes the accent color while there is something to push) and the
/// inspector toggle. On the overview: "Overview" and the workspace, Fetch
/// all / Pull all and the palette. Below 600px the remote buttons drop their
/// labels (kept as tooltips).
class RepoToolbar extends StatelessWidget {
  const RepoToolbar({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (onRepo, busy, behind, ahead, workspace, pullable, bulkIdle, inspectorShown, head) = AppScope.select(context, (m) {
      final snap = m.snap;
      FfiBranch? head;
      for (final b in m.refs.branches) {
        if (b.isHead && b.kind == FfiBranchKind.local) head = b;
      }
      return (
        snap.repo != null && m.view != FfiView.overview,
        snap.transfer != null,
        head?.behind ?? 0,
        head?.ahead ?? 0,
        snap.activeWorkspace < snap.workspaces.length ? snap.workspaces[snap.activeWorkspace].name : null,
        snap.overview.where((r) => r.pullable).length,
        snap.bulk == null && snap.overview.isNotEmpty,
        m.inspectorShown,
        snap.repo == null ? null : (snap.repo!.headBranch ?? tr('detached')),
      );
    });
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    const title = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2);

    return LayoutBuilder(builder: (context, box) {
      final labels = box.maxWidth >= 700;
      return Container(
        height: 52,
        color: Theme.of(context).colorScheme.surface,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          // What the buttons leave: the titles take what they need of it
          // (truncated when a long repository or branch name wouldn't fit),
          // the activity gets the rest.
          Expanded(
            child: LayoutBuilder(builder: (context, room) {
              return Row(children: [
                // The activity keeps at least ~130 px beside them.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: math.max(0, room.maxWidth - 140)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (onRepo) ...[
                      if (head != null && room.maxWidth >= 420) ...[
                        Flexible(child: _HeadLabel(name: head, ahead: ahead, behind: behind)),
                        const SizedBox(width: 12),
                      ],
                      const Flexible(flex: 2, child: _PaletteTrigger()),
                    ] else ...[
                      Flexible(child: Text(tr('Overview'), maxLines: 1, overflow: TextOverflow.ellipsis, style: title)),
                      if (workspace != null) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(workspace,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: _dim(context))),
                        ),
                      ],
                    ],
                  ]),
                ),
                const SizedBox(width: 12),
                const Expanded(child: Activity()),
              ]);
            }),
          ),
          const SizedBox(width: 6),
          if (onRepo) ...[
            ChromeButton(
                icon: Icons.sync,
                label: tr('Fetch'),
                tooltip: '${tr('Fetch')}  ${shortcutLabel('F', shift: true)}',
                showLabel: labels,
                quiet: true,
                onPressed: busy ? null : () => model.send(const FfiCommand.fetch())),
            const SizedBox(width: 6),
            ChromeButton(
                icon: Icons.south,
                label: tr('Pull'),
                tooltip: '${tr('Pull')}  ${shortcutLabel('↓', shift: true)}',
                showLabel: labels,
                count: behind,
                quiet: true,
                onPressed: busy ? null : () => model.send(const FfiCommand.pull())),
            const SizedBox(width: 6),
            ChromeButton(
                icon: Icons.north,
                label: tr('Push'),
                tooltip: '${tr('Push')}  ${shortcutLabel('↑', shift: true)}',
                showLabel: labels,
                count: ahead,
                // A quiet button like its neighbours, filled with the
                // accent while there is something to push.
                quiet: ahead == 0,
                filled: ahead > 0,
                onPressed: busy ? null : () => model.send(const FfiCommand.push())),
            const SizedBox(width: 10),
            Container(width: 1, height: 20, color: separator(context)),
            const SizedBox(width: 4),
          ] else ...[
            ChromeButton(
                icon: Icons.sync,
                label: tr('Fetch all'),
                showLabel: labels,
                onPressed: bulkIdle ? () => model.send(const FfiCommand.fetchAll()) : null),
            const SizedBox(width: 6),
            ChromeButton(
                icon: Icons.south,
                label: tr('Pull all'),
                showLabel: labels,
                count: pullable,
                filled: true,
                onPressed: !bulkIdle || pullable == 0 ? null : () => model.send(const FfiCommand.pullAll())),
            const SizedBox(width: 6),
          ],
          if (!onRepo)
            _IconTool(
                icon: Icons.search,
                hint: mac ? '⌘K' : 'Ctrl+K',
                tooltip: mac ? tr('Command palette  ⌘K') : tr('Command palette  Ctrl+K'),
                onPressed: () => model.togglePalette()),
          if (onRepo)
            _IconTool(
                icon: Icons.view_sidebar_outlined,
                glyph: (color) => CustomPaint(
                      size: const Size(16, 13),
                      painter: _InspectorGlyph(shown: inspectorShown, color: color),
                    ),
                tooltip: tr('Show or hide the inspector'),
                onPressed: model.toggleInspector),
        ]),
      );
    });
  }
}

/// Dimmer than `secondary`: shortcut hints, folders, the workspace beside a
/// title.
Color _dim(BuildContext context) => Theme.of(context).colorScheme.outline;

/// A compact labelled button of the window chrome — toolbar, diff and hunk
/// headers, banners. Outlined (a hairline, or `color` at half strength, on
/// the content surface) or `filled` with `color` (the accent by default),
/// with an optional icon, a dim trailing `hint` (a shortcut) and a `count`
/// badge (hidden at zero). Without `showLabel` only the icon and count
/// remain, the label moving to the tooltip. Dimmed when `onPressed` is null.
class ChromeButton extends StatelessWidget {
  const ChromeButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.hint,
    this.count = 0,
    this.filled = false,
    this.quiet = false,
    this.color,
    this.tooltip,
    this.showLabel = true,
    this.height = 30,
    this.fontSize = 12.5,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final String? hint;
  final int count;
  final bool filled;

  /// A toolbar action: its icon and label step back, and a `color` tints
  /// them without outlining the button.
  final bool quiet;
  final Color? color;
  final String? tooltip;
  final bool showLabel;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = height <= 26;
    final fg = filled ? scheme.onPrimary : (color ?? (quiet ? scheme.onSurfaceVariant : scheme.onSurface));
    final text = showLabel || icon == null;
    final button = Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      // Neutral buttons are ghosts (no fill, no outline; the hover shows
      // them); a colored one keeps a light outline in its color.
      child: Material(
        color: filled ? (color ?? accent(context)) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(small ? 6 : 7),
          side: filled || quiet || color == null ? BorderSide.none : BorderSide(color: color!.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: text ? (small ? 8 : 10) : 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) Icon(icon, size: fontSize + 2, color: fg),
              if (icon != null && text) const SizedBox(width: 5),
              if (text)
                Text(label,
                    maxLines: 1, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w500, color: fg)),
              if (hint != null && text) ...[
                const SizedBox(width: 6),
                Text(hint!,
                    style: TextStyle(
                        fontSize: fontSize - 2, color: filled ? fg.withValues(alpha: 0.7) : _dim(context))),
              ],
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: filled ? fg.withValues(alpha: 0.22) : scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('$count',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: filled ? fg : secondary(context),
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
    final tip = tooltip ?? (text ? null : label);
    return tip == null ? button : Tooltip(message: tip, child: button);
  }
}

/// The window with its trailing panel: a frame and the panel's edge, the
/// panel filled in while the inspector shows (plain strokes, like the other
/// drawn glyphs of the chrome).
class _InspectorGlyph extends CustomPainter {
  const _InspectorGlyph({required this.shown, required this.color});
  final bool shown;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final frame = RRect.fromRectAndRadius(
        Rect.fromLTRB(0.7, 0.7, size.width - 0.7, size.height - 0.7), const Radius.circular(2.6));
    final edge = size.width * 0.62;
    if (shown) {
      canvas.save();
      canvas.clipRRect(frame);
      canvas.drawRect(
          Rect.fromLTRB(edge, 0, size.width, size.height), Paint()..color = color.withValues(alpha: 0.28));
      canvas.restore();
    }
    canvas.drawRRect(frame, stroke);
    canvas.drawLine(Offset(edge, 0.7), Offset(edge, size.height - 0.7), stroke);
  }

  @override
  bool shouldRepaint(_InspectorGlyph old) => old.shown != shown || old.color != color;
}

/// A borderless toolbar icon, with an optional dim shortcut `hint` beside
/// it, or a drawn `glyph` in place of the icon.
class _IconTool extends StatelessWidget {
  const _IconTool(
      {required this.icon,
      required this.tooltip,
      required this.onPressed,
      this.hint,
      this.glyph});
  final IconData icon;

  /// Drawn in place of `icon`, in the tool's color.
  final Widget Function(Color color)? glyph;
  final String tooltip;
  final VoidCallback? onPressed;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final color = onPressed == null ? secondary(context).withValues(alpha: 0.4) : secondary(context);
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              glyph?.call(color) ?? Icon(icon, size: 17, color: color),
              if (hint != null) ...[
                const SizedBox(width: 4),
                Text(hint!, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _dim(context))),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// The command palette as a quiet search line at the leading edge of the
/// toolbar: everything that has no button (new branch, stash, tag, switching
/// branch…) is one ⌘K away.
class _PaletteTrigger extends StatelessWidget {
  const _PaletteTrigger();

  @override
  Widget build(BuildContext context) {
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    return Tooltip(
      message: mac ? tr('Command palette  ⌘K') : tr('Command palette  Ctrl+K'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: separator(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => AppScope.read(context).togglePalette(),
            // Squeezed by the toolbar, it keeps the icon alone.
            child: LayoutBuilder(
              builder: (context, box) => Container(
                height: 30,
                padding: box.maxWidth < 150 ? EdgeInsets.zero : const EdgeInsets.only(left: 10, right: 6),
                alignment: Alignment.center,
                child: box.maxWidth < 150
                    ? Icon(Icons.search, size: 15, color: _dim(context))
                    : Row(children: [
                        Icon(Icons.search, size: 15, color: _dim(context)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(tr('Search or run an action'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: _dim(context))),
                        ),
                        const SizedBox(width: 8),
                        KeyHint(mac ? '⌘K' : 'Ctrl+K'),
                      ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The checked-out branch at the leading edge of the toolbar, with what it
/// has to push (↑) and pull (↓).
class _HeadLabel extends StatelessWidget {
  const _HeadLabel({required this.name, required this.ahead, required this.behind});
  final String name;
  final int ahead;
  final int behind;

  @override
  Widget build(BuildContext context) {
    const figures = [FontFeature.tabularFigures()];
    TextStyle count(Color c) => TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c, fontFeatures: figures);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.call_split, size: 15, color: accent(context)),
      const SizedBox(width: 6),
      Flexible(
        child: Text(name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: -0.2)),
      ),
      if (behind > 0) ...[const SizedBox(width: 8), Text('↓$behind', style: count(accent(context)))],
      if (ahead > 0) ...[SizedBox(width: behind > 0 ? 4 : 8), Text('↑$ahead', style: count(Palette.add))],
    ]);
  }
}

/// Work in progress — a transfer, a bulk op, a busy message — or the
/// polling fallback when live refresh is unavailable; nothing otherwise.
/// Each kind fades into the next (the widgets are built from this frame's
/// values, so the one fading out keeps showing what it showed).
class Activity extends StatelessWidget {
  const Activity({super.key});

  @override
  Widget build(BuildContext context) {
    final (transfer: t, bulk: bulk, busy: busy, polling: polling) = AppScope.select(
      context,
      (m) => (
        transfer: m.snap.transfer,
        bulk: m.snap.bulk,
        busy: m.snap.busy,
        polling: !m.snap.watcherOk && m.snap.repo != null,
      ),
    );
    final style = TextStyle(fontSize: 12.5, color: secondary(context));
    // Both the bar and the line shrink when the toolbar is tight (the line
    // is in the tooltip in full).
    Widget bar(double? v) => Flexible(
        child: SizedBox(
            width: 80,
            child: LinearProgressIndicator(value: v, minHeight: 4, borderRadius: BorderRadius.circular(2))));
    Widget line(String text) => Flexible(
        flex: 3,
        child: Tooltip(message: text, child: Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis)));
    final List<Widget> children;
    final String kind;
    if (t != null) {
      kind = 'transfer';
      children = [
        bar(t.indeterminate ? null : t.fraction),
        const SizedBox(width: 8),
        line('${CoreText.translate(t.label)} — ${CoreText.translate(t.detail)}'),
      ];
    } else if (bulk != null) {
      kind = 'bulk';
      children = [
        bar(bulk.done / (bulk.total == 0 ? 1 : bulk.total)),
        const SizedBox(width: 8),
        line(bulk.verb == 'Pulling'
            ? tr('Pulling %u/%u repositories…', [bulk.done, bulk.total])
            : tr('Fetching %u/%u repositories…', [bulk.done, bulk.total])),
      ];
    } else if (busy != null) {
      kind = 'busy';
      children = [
        const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6)),
        const SizedBox(width: 8),
        line(CoreText.translate(busy)),
      ];
    } else if (polling) {
      kind = 'polling';
      children = [
        Flexible(
          child: Tooltip(
            message: tr('Live refresh unavailable — polling instead'),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.refresh, size: 14, color: secondary(context)),
              const SizedBox(width: 4),
              Flexible(child: Text(tr('Polling'), style: style, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ),
        ),
      ];
    } else {
      kind = 'idle';
      children = const [];
    }
    return AnimatedSwitcher(
      duration: Motion.of(context),
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      layoutBuilder: (current, previous) =>
          Stack(alignment: Alignment.centerRight, children: [...previous, ?current]),
      child: ConstrainedBox(
        key: ValueKey(kind),
        constraints: const BoxConstraints(maxWidth: 320),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// A warn-tinted strip while an operation waits on its conflicts or commit, with Resolve and Abort.
class OngoingBanner extends StatelessWidget {
  const OngoingBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final ongoing = AppScope.select(context, (m) => m.snap.repo == null ? null : m.snap.ongoing);
    if (ongoing == null) return const SizedBox.shrink();
    final n = ongoing.conflicts.length;
    final left = switch (n) {
      0 => switch (ongoing.op) {
          FfiOperation_Rebase(ours: true) => tr('continue it from the commit box'),
          FfiOperation_Rebase() => tr('continue it with git'),
          _ => tr('commit to conclude it'),
        },
      1 => tr('1 conflicted file'),
      _ => tr('%lld conflicted files', [n]),
    };
    final what = switch (ongoing.op) {
      FfiOperation_Merge() => tr('Merge in progress'),
      FfiOperation_CherryPick() => tr('Cherry-pick in progress'),
      FfiOperation_Revert() => tr('Revert in progress'),
      FfiOperation_Rebase(picks: true, :final branch, :final step, :final total) =>
        tr('Cherry-picking onto “%@”, stopped at commit %lld of %lld', [branch, step, total]),
      FfiOperation_Rebase(:final branch, :final step, :final total) =>
        tr('Rebasing “%@”, stopped at commit %lld of %lld', [branch, step, total]),
      FfiOperation_Conflicts() => null,
    };
    return Container(
      decoration: BoxDecoration(
        color: Palette.warn.withValues(alpha: 0.10),
        border: Border(bottom: BorderSide(color: separator(context))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(children: [
        const Icon(Icons.merge, size: 16, color: Palette.warn),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            what == null ? left : '$what — $left',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ),
        if (n > 0) ...[
          const SizedBox(width: 10),
          ChromeButton(
            label: tr('Resolve'),
            filled: true,
            color: Palette.warn,
            height: 26,
            fontSize: 12,
            onPressed: () => model.send(FfiCommand.showConflict(path: ongoing.conflicts.first)),
          ),
        ],
        // A stash applied with conflicts has nothing to abort.
        if (ongoing.op is! FfiOperation_Conflicts) ...[
          const SizedBox(width: 6),
          ChromeButton(
            label: abortLabel(ongoing.op),
            color: Palette.remove,
            height: 26,
            fontSize: 12,
            onPressed: () => model.openConfirm(AbortConfirm(ongoing.op)),
          ),
        ],
      ]),
    );
  }
}
