/// The workspaces as a rail of tiles on the window's leading edge (click to enter, drag to reorder); Settings at its foot.
library;

import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'keys.dart';
import 'menus.dart';
import 'pressable.dart';
import 'workspace_look.dart';

class WorkspaceRail extends StatelessWidget {
  const WorkspaceRail({super.key});

  static const width = 56.0;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (workspaces, active) = AppScope.select(
      context,
      (m) => (
        [for (final w in m.snap.workspaces) (w.name, w.repos.length, WorkspaceLook.of(w))],
        m.snap.activeWorkspace,
      ),
    );
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      color: scheme.surfaceContainerLow,
      child: Column(children: [
        // macOS: room for the traffic lights, which overflow the rail (no hairline under them).
        SizedBox(height: Theme.of(context).platform == TargetPlatform.macOS ? 44 : 10),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(border: Border(right: BorderSide(color: separator(context)))),
            child: Column(children: [
              Expanded(
                child: ReorderableListView(
                  padding: EdgeInsets.zero,
                  buildDefaultDragHandles: false,
                  // The dragged tile as it is (no Material elevation), in the overlay, out of the AppScope.
                  proxyDecorator: (child, _, _) => AppScope(model: model, child: child),
                  onReorderItem: model.moveWorkspace,
                  footer: Column(children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Center(child: Container(width: 24, height: 1, color: separator(context))),
                    ),
                    _RailButton(
                      icon: Icons.add,
                      label: tr('New workspace…'),
                      outlined: true,
                      onTap: () => model.openSheet(const NewWorkspaceSheet()),
                    ),
                  ]),
                  children: [
                    for (final (i, (name, count, look)) in workspaces.indexed)
                      ReorderableDragStartListener(
                        key: ValueKey(i),
                        index: i,
                        child: _WorkspaceTile(
                          name: name,
                          look: look,
                          tooltip: [
                            name,
                            repositoryCount(count),
                            if (i < 9) shortcutLabel('${i + 1}', alt: true),
                          ].join(' · '),
                          active: i == active,
                          onTap: () => model.enterWorkspace(i),
                          onSecondaryTapDown: (d) => showContextMenu(
                              context, d.globalPosition, workspaceMenuEntries(model, i, name, workspaces.length)),
                        ),
                      ),
                  ],
                ),
              ),
              _RailButton(
                icon: Icons.settings_outlined,
                label: tr('Settings'),
                onTap: () => model.openSettings(SettingsTab.general),
              ),
              const SizedBox(height: 8),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// A workspace: its badge (a squircle when active, round otherwise) and a bar on the leading edge.
class _WorkspaceTile extends StatefulWidget {
  const _WorkspaceTile({
    required this.name,
    required this.look,
    required this.tooltip,
    required this.active,
    required this.onTap,
    required this.onSecondaryTapDown,
  });
  final String name;
  final WorkspaceLook look;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;
  final GestureTapDownCallback onSecondaryTapDown;

  @override
  State<_WorkspaceTile> createState() => _WorkspaceTileState();
}

class _WorkspaceTileState extends State<_WorkspaceTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Pressable(
          onTap: widget.onTap,
          onSecondaryTapDown: widget.onSecondaryTapDown,
          selected: active,
          label: widget.name,
          radius: 12,
          child: SizedBox(
            height: 46,
            child: Stack(alignment: Alignment.center, children: [
              Positioned(
                left: 0,
                child: AnimatedContainer(
                  duration: Motion.hover(context, active || _hovered),
                  width: 4,
                  height: active ? 26 : (_hovered ? 12 : 0),
                  decoration: BoxDecoration(
                    color: scheme.onSurface,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(3)),
                  ),
                ),
              ),
              WorkspaceBadge(widget.name, look: widget.look, size: 34, radius: active || _hovered ? 10 : 17),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A round icon button of the rail: "New workspace…" (outlined) after the workspaces, Settings at the foot.
class _RailButton extends StatelessWidget {
  const _RailButton({required this.icon, required this.label, required this.onTap, this.outlined = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: SizedBox(
          height: 46,
          child: Center(
            child: Pressable(
              onTap: onTap,
              label: label,
              radius: 17,
              child: Container(
                width: 34,
                height: 34,
                decoration: outlined
                    ? BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: separator(context)),
                      )
                    : null,
                child: Icon(icon, size: 18, color: secondary(context)),
              ),
            ),
          ),
        ),
      );
}
