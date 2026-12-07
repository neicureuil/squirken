/// The workspaces as a rail of tiles on the window's leading edge: one click enters another workspace.
library;

import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'keys.dart';
import 'pressable.dart';
import 'sidebar.dart';

class WorkspaceRail extends StatelessWidget {
  const WorkspaceRail({super.key});

  static const width = 56.0;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (workspaces, active) = AppScope.select(
      context,
      (m) => ([for (final w in m.snap.workspaces) (w.name, w.repos.length)], m.snap.activeWorkspace),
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
            child: ListView(padding: EdgeInsets.zero, children: [
              for (final (i, (name, count)) in workspaces.indexed)
                _WorkspaceTile(
                  name: name,
                  tooltip: [
                    name,
                    repositoryCount(count),
                    if (i < 9) shortcutLabel('${i + 1}', alt: true),
                  ].join(' · '),
                  active: i == active,
                  onTap: () => model.enterWorkspace(i),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Center(child: Container(width: 24, height: 1, color: separator(context))),
              ),
              _AddTile(onTap: () => model.openSheet(const NewWorkspaceSheet())),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// A workspace: its monogram (a squircle when active, round otherwise) and a bar on the leading edge.
class _WorkspaceTile extends StatefulWidget {
  const _WorkspaceTile({required this.name, required this.tooltip, required this.active, required this.onTap});
  final String name;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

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
              MonogramTile(widget.name, size: 34, radius: active || _hovered ? 10 : 17),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "New workspace…" at the end of the rail.
class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tr('New workspace…'),
        child: SizedBox(
          height: 46,
          child: Center(
            child: Pressable(
              onTap: onTap,
              label: tr('New workspace…'),
              radius: 17,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: separator(context)),
                ),
                child: Icon(Icons.add, size: 18, color: secondary(context)),
              ),
            ),
          ),
        ),
      );
}
