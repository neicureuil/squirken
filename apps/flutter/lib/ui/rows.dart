/// The sidebar's ref rows (branch tree, branch, eye toggle, stash), plus the
/// `SidebarTile` they share (selection, hover, indentation).
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'file_row.dart';
import 'graph/graph_layout.dart';
import 'menus.dart';
import 'motion.dart';
import 'pressable.dart';

/// Tertiary (more dimmed than secondary) text: `faintText`, ≥ 4.5:1.
Color tertiary(BuildContext context) => faintText(context);

/// One row of the source list: rounded selection / hover background, indented
/// by `depth`. `builder` gets whether the pointer is over the row.
class SidebarTile extends StatefulWidget {
  const SidebarTile({
    super.key,
    required this.builder,
    this.selected = false,
    this.depth = 0,
    this.onTap,
    this.onSecondaryTapDown,
    this.tooltip,
  });

  final Widget Function(BuildContext context, bool hovered) builder;
  final bool selected;
  final int depth;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onSecondaryTapDown;
  final String? tooltip;

  @override
  State<SidebarTile> createState() => _SidebarTileState();
}

class _SidebarTileState extends State<SidebarTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    Widget tile = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Pressable(
        onTap: widget.onTap,
        onSecondaryTapDown: widget.onSecondaryTapDown,
        selected: widget.selected,
        mouseCursor: MouseCursor.defer,
        child: AnimatedContainer(
          duration: Motion.hover(context, widget.selected || _hovered),
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 0.5),
          padding: EdgeInsets.only(left: 8 + widget.depth * 14.0, right: 8, top: 4, bottom: 4),
          decoration: BoxDecoration(
            color: widget.selected
                ? selectionColor(context)
                : _hovered
                    ? hoverColor(context)
                    : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontSize: 13),
            child: widget.builder(context, _hovered),
          ),
        ),
      ),
    );
    if (widget.tooltip != null) {
      tile = Tooltip(message: widget.tooltip!, waitDuration: Motion.rowTip, child: tile);
    }
    return tile;
  }
}

/// A branch, or a folder of branches (a `/`-separated name prefix).
class TreeNode {
  TreeNode({required this.id, required this.name, this.branch, List<TreeNode>? children})
      : children = children ?? [];

  final String id;
  final String name;
  final FfiBranch? branch;
  List<TreeNode> children;

  /// Full refs of every branch under this node.
  List<String> get leafRefs =>
      branch != null ? [branch!.fullRef] : [for (final c in children) ...c.leafRefs];
}

/// A branch tree flattened into sidebar rows: folders as disclosure rows
/// (local folders default open, remote ones closed; `model.toggledFolders`
/// holds the ones in their other state), branches as `BranchRow`s.
class BranchTree {
  const BranchTree({required this.nodes, required this.section, required this.remote});

  final List<TreeNode> nodes;
  final String section;
  final bool remote;

  List<Widget> rows(AppModel model, {int depth = 0}) {
    final out = <Widget>[];
    for (final node in nodes) {
      final branch = node.branch;
      if (branch != null) {
        out.add(BranchRow(key: ValueKey('$section:${node.id}'), branch: branch, label: node.name, depth: depth));
        continue;
      }
      final key = '$section:${node.id}';
      final expanded = model.toggledFolders.contains(key) == remote;
      out.add(_FolderRow(
        key: ValueKey(key),
        node: node,
        depth: depth,
        expanded: expanded,
        icon: remote && !node.id.contains('/') ? Icons.cloud_outlined : Icons.folder_outlined,
        onToggle: () {
          final open = !expanded;
          if (open == remote) {
            model.toggledFolders.add(key);
          } else {
            model.toggledFolders.remove(key);
          }
          model.changed();
        },
      ));
      if (expanded) {
        out.addAll(BranchTree(nodes: node.children, section: section, remote: remote)
            .rows(model, depth: depth + 1));
      }
    }
    return out;
  }
}

/// A folder of branches: disclosure, name, and an eye for all its branches.
class _FolderRow extends StatelessWidget {
  const _FolderRow({
    super.key,
    required this.node,
    required this.depth,
    required this.expanded,
    required this.icon,
    required this.onToggle,
  });

  final TreeNode node;
  final int depth;
  final bool expanded;
  final IconData icon;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => SidebarTile(
        depth: depth,
        onTap: onToggle,
        // The icon sits in the same column as the branches'; the chevron
        // closes the row, and the eye only shows when it has something to
        // say (pointer over the row, or branches hidden).
        builder: (context, hovered) {
          final refs = node.leafRefs;
          final hidden = AppScope.select(
              context, (m) => refs.isNotEmpty && refs.every(m.snap.refFilter.hidden.contains));
          return Row(children: [
            Icon(icon, size: 14, color: tertiary(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(node.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hidden ? tertiary(context) : null)),
            ),
            if (hovered || hidden) ...[EyeToggle(refs: refs), const SizedBox(width: 4)],
            Chevron(expanded: expanded, size: 14, color: tertiary(context)),
          ]);
        },
      );
}

/// A branch: head check / remote cloud / branch icon, name, ahead / behind,
/// and on hover the graph eye and (local, not checked out) delete. A click
/// previews its tip; a double click checks it out.
class BranchRow extends StatelessWidget {
  const BranchRow({super.key, required this.branch, required this.label, this.depth = 0});

  final FfiBranch branch;
  final String label;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (hidden, head) = AppScope.select(
        context, (m) => (m.snap.refFilter.hidden.contains(branch.fullRef), m.snap.repo?.headBranch));
    final remote = branch.kind == FfiBranchKind.remote;
    final caption = TextStyle(fontSize: 11, color: secondary(context));
    // The current branch takes another branch dropped on it (merge it in,
    // or rebase onto it); every other branch can be dragged there.
    if (branch.isHead && !remote) {
      return DragTarget<BranchDrag>(
        onWillAcceptWithDetails: (details) => details.data.branch.fullRef != branch.fullRef,
        onAcceptWithDetails: (details) {
          final m = AppScope.read(context);
          final dropped = details.data.branch;
          final target = dropped.target;
          showContextMenu(context, details.offset, [
            MenuEntry(tr('Merge %@ into %@', [dropped.name, branch.name]),
                () => m.send(FfiCommand.mergeInto(rev: dropped.name))),
            if (target != null) ...rebaseOntoEntries(m, dropped.name, target),
          ]);
        },
        builder: (context, candidates, _) => _tile(context, model, hidden, remote, caption, candidates.isNotEmpty),
      );
    }
    final tile = _tile(context, model, hidden, remote, caption, false);
    if (head == null) return tile;
    return Draggable<BranchDrag>(
      data: BranchDrag(branch),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: DragChip(branch.name, icon: remote ? Icons.cloud_outlined : Icons.call_split),
      child: tile,
    );
  }

  Widget _tile(
      BuildContext context, AppModel model, bool hidden, bool remote, TextStyle caption, bool dropping) {
    final figures = const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return SidebarTile(
      // The checked-out branch is the sidebar's one highlighted row.
      selected: dropping || (branch.isHead && !remote),
      depth: depth,
      tooltip: remote ? tr('Double-click to check out a tracking branch') : tr('Double-click to check out'),
      onTap: () => AppScope.read(context).branchClicked(branch),
      onSecondaryTapDown: (d) =>
          showContextMenu(context, d.globalPosition, branchMenuEntries(AppScope.read(context), branch)),
      builder: (context, hovered) => Row(children: [
        Icon(
          // Under its remote's folder (which carries the cloud), a remote
          // branch is a branch like the others.
          remote && depth == 0 ? Icons.cloud_outlined : Icons.call_split,
          size: 14,
          color: branch.isHead ? accent(context) : tertiary(context),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: branch.isHead ? FontWeight.w600 : FontWeight.normal,
              color: hidden ? tertiary(context) : null,
            ),
          ),
        ),
        if (branch.behind > 0) ...[
          const SizedBox(width: 4),
          Text('↓${branch.behind}', style: figures.copyWith(color: accent(context))),
        ],
        if (branch.ahead > 0) ...[
          const SizedBox(width: 4),
          Text('↑${branch.ahead}', style: figures.copyWith(color: Palette.add)),
        ],
        if (hovered || hidden) ...[const SizedBox(width: 4), EyeToggle(refs: [branch.fullRef])],
        if (hovered && branch.kind == FfiBranchKind.local && !branch.isHead) ...[
          const SizedBox(width: 4),
          _IconAction(
            icon: Icons.delete_outline,
            tooltip: tr('Delete branch'),
            onTap: () => model.openConfirm(DeleteBranchConfirm(branch.name)),
          ),
        ],
      ]),
    );
  }
}

/// Hide / show branches in the graph.
class EyeToggle extends StatelessWidget {
  const EyeToggle({super.key, required this.refs});
  final List<String> refs;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final hidden =
        AppScope.select(context, (m) => refs.isNotEmpty && refs.every(m.snap.refFilter.hidden.contains));
    return _IconAction(
      icon: hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
      tooltip: hidden ? tr('Show in graph') : tr('Hide from graph'),
      onTap: () => model.send(FfiCommand.setBranchesHidden(refs: refs, hidden: !hidden)),
    );
  }
}

/// A small borderless icon button (row accessories).
class _IconAction extends StatelessWidget {
  const _IconAction({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Pressable(
          onTap: onTap,
          label: tooltip,
          radius: 4,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Icon(icon, size: 13, color: secondary(context)),
          ),
        ),
      );
}

/// A stash: its message, then `stash@{n} · branch · when`. A click opens it
/// in the inspector, like a commit. `depth` indents it (nested refs).
class StashRow extends StatelessWidget {
  const StashRow({super.key, required this.stash, this.depth = 0});
  final FfiStash stash;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final selected = AppScope.select(context, (m) {
      final selection = m.snap.selection;
      return selection is FfiSelection_Commit && selection.oid == stash.oid;
    });
    final branch = stash.branch;
    return SidebarTile(
      selected: selected,
      depth: depth,
      onTap: () => model.send(FfiCommand.selectCommit(oid: stash.oid)),
      onSecondaryTapDown: (d) => showContextMenu(context, d.globalPosition, stashMenuEntries(model, stash)),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(stash.message, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 1),
          Text(
            tr('stash@{%u}%@ · %@', [
              stash.index,
              branch != null ? ' · $branch' : '',
              Fmt.relative(stash.time),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: secondary(context)),
          ),
        ],
      ),
    );
  }
}

/// A worktree of the repository: a click opens it.
class WorktreeRow extends StatelessWidget {
  const WorktreeRow({super.key, required this.worktree});
  final FfiWorktree worktree;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final head = worktree.branch ?? (worktree.head != null ? shortSha(worktree.head!) : '');
    final where = worktree.prunable
        ? tr('missing')
        : worktree.name == null
        ? tr('main')
        : '';
    return SidebarTile(
      selected: worktree.current,
      tooltip: worktree.path,
      onTap: worktree.current || worktree.prunable ? null : () => model.open(worktree.path),
      onSecondaryTapDown: (d) => showContextMenu(context, d.globalPosition, worktreeMenuEntries(model, worktree)),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lastPathComponent(worktree.path), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 1),
          Text(
            [head, where].where((s) => s.isNotEmpty).join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: worktree.prunable ? Palette.remove : secondary(context)),
          ),
        ],
      ),
    );
  }
}
