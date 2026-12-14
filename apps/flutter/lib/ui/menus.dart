/// The right-click menus: the ref's own
/// actions (checkout, merge, graph visibility, delete…), then the actions on
/// its commit. Each `…MenuEntries` builds the items; `showContextMenu` pops
/// them at the pointer.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../theme.dart';
import 'graph/graph_layout.dart';
import 'keys.dart';
import 'pressable.dart';
import 'sheets.dart' show forgePrefix;

/// One menu item, or a divider (`label == null`). Text only: the labels
/// are verbs, and a column of stock icons weighed on every menu.
class MenuEntry {
  const MenuEntry(this.label, this.onTap, {this.destructive = false});
  const MenuEntry.divider()
      : label = null,
        onTap = null,
        destructive = false;

  final String? label;
  final VoidCallback? onTap;
  final bool destructive;
}

/// Pops `entries` at `position` (global coordinates).
Future<void> showContextMenu(BuildContext context, Offset position, List<MenuEntry> entries) async {
  if (entries.isEmpty) return;
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  final local = overlay.globalToLocal(position);
  final items = <PopupMenuEntry<int>>[];
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i];
    if (e.label == null) {
      if (items.isNotEmpty && items.last is! MenuSeparator) items.add(const MenuSeparator());
      continue;
    }
    items.add(MenuRow<int>(value: i, label: e.label!, destructive: e.destructive));
  }
  if (items.isNotEmpty && items.last is MenuSeparator) items.removeLast();
  final picked = await showMenu<int>(
    context: context,
    position: RelativeRect.fromRect(local & const Size(1, 1), Offset.zero & overlay.size),
    constraints: menuConstraints,
    popUpAnimationStyle: menuAnimation,
    items: items,
  );
  if (picked != null) entries[picked].onTap?.call();
}

/// Every menu of the app: wide enough that a label never wraps, and quick
/// to appear.
const menuConstraints = BoxConstraints(minWidth: 190, maxWidth: 460);
const menuAnimation = AnimationStyle(duration: Duration(milliseconds: 140), curve: Motion.enter);

/// A menu item in the app's own style (not Material's full-bleed row): a
/// 28px line with an inset, rounded highlight under the pointer. `checked`
/// (non-null) reserves a leading column for a check mark — give it to every
/// row of a group of choices; `trailing` sits against the trailing edge.
class MenuRow<T> extends PopupMenuEntry<T> {
  const MenuRow({
    super.key,
    required this.value,
    required this.label,
    this.checked,
    this.indent = false,
    this.trailing = const [],
    this.destructive = false,
    this.enabled = true,
  });

  final T value;
  final String label;
  final bool? checked;

  /// Lines the label up with checkable rows of the same menu.
  final bool indent;
  final List<Widget> trailing;
  final bool destructive;
  final bool enabled;

  @override
  double get height => 28;

  @override
  bool represents(T? value) => value == this.value;

  @override
  State<MenuRow<T>> createState() => _MenuRowState<T>();
}

class _MenuRowState<T> extends State<MenuRow<T>> {
  bool _hovered = false;

  /// The keyboard is on the row (↑ / ↓ through the menu): lit like a hover.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = !widget.enabled
        ? scheme.outline.withValues(alpha: 0.6)
        : widget.destructive
            ? Palette.remove
            : scheme.onSurface;
    final lit = (_hovered || _focused) && widget.enabled;
    // Focusable, so the menu's arrow keys move through the rows and Return
    // picks one (as with Material's own items).
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Pressable(
        onTap: widget.enabled ? () => Navigator.pop<T>(context, widget.value) : null,
        checked: widget.checked,
        focusRing: false,
        onHighlight: (on) => setState(() => _focused = on),
        child: AnimatedContainer(
          duration: Motion.hover(context, lit),
          height: 28,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: lit ? hoverColor(context) : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(children: [
            if (widget.checked != null || widget.indent)
              SizedBox(
                width: 20,
                child: widget.checked == true
                    ? Align(alignment: Alignment.centerLeft, child: Icon(Icons.check, size: 14, color: color))
                    : null,
              ),
            Expanded(
              child: Text(widget.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: color)),
            ),
            if (widget.trailing.isNotEmpty) ...[const SizedBox(width: 20), ...widget.trailing],
          ]),
        ),
      ),
    );
  }
}

/// A hairline between groups, inset like the items' highlight.
class MenuSeparator extends PopupMenuEntry<Never> {
  const MenuSeparator({super.key});

  @override
  double get height => 9;

  @override
  bool represents(void value) => false;

  @override
  State<MenuSeparator> createState() => _MenuSeparatorState();
}

class _MenuSeparatorState extends State<MenuSeparator> {
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Container(height: 1, color: separator(context)),
      );
}

String _head(AppModel model) => model.snap.repo?.headBranch ?? 'HEAD';

/// Rebase the current branch onto `oid` (`label`: the branch or short SHA shown); none while detached or onto HEAD.
List<MenuEntry> rebaseOntoEntries(AppModel model, String label, String oid) {
  final repo = model.snap.repo;
  final head = repo?.headBranch;
  if (head == null || oid == repo?.headOid) return const [];
  return [MenuEntry(tr('Rebase %@ onto %@…', [head, label]), () => model.send(FfiCommand.planRebase(onto: oid)))];
}

/// A commit row's menu. `branches`: the branches decorating the commit (each
/// offered as a checkout and a merge); `tags`: its tags (each offered as a push).
List<MenuEntry> commitMenuEntries(AppModel model, String oid,
        {List<FfiRefLabel> branches = const [], List<FfiRefLabel> tags = const []}) => [
      if (tags.isNotEmpty) ...[
        for (final t in tags)
          MenuEntry(tr('Push tag %@', [t.name]), () => model.send(FfiCommand.pushTag(name: t.name))),
        const MenuEntry.divider(),
      ],
      if (branches.isNotEmpty) ...[
        for (final b in branches)
          b.kind == FfiRefKind.remoteBranch
              ? MenuEntry(tr('Checkout %@', [localNameForRemote(remote: b.name)]),
                  () => model.send(FfiCommand.checkoutRemote(name: b.name)))
              : MenuEntry(tr('Checkout %@', [b.name]),
                  () => model.send(FfiCommand.switchBranch(name: b.name))),
        for (final b in branches.where((b) => b.kind == FfiRefKind.remoteBranch))
          MenuEntry(tr('Checkout %@ (detached)', [b.name]),
              () => model.send(FfiCommand.checkoutCommit(oid: oid))),
        for (final b in branches)
          MenuEntry(tr('Merge %@ into %@', [b.name, _head(model)]),
              () => model.send(FfiCommand.mergeInto(rev: b.name))),
        for (final b in branches) ...rebaseOntoEntries(model, b.name, oid),
        const MenuEntry.divider(),
      ],
      // A branch label already offers the rebase onto this commit.
      ...commitActionEntries(model, oid, rebase: branches.isEmpty),
    ];

/// The menu of several commits selected together (`oids` newest first, as the graph lists them).
List<MenuEntry> selectedCommitsMenuEntries(AppModel model, List<String> oids) => [
      // Both act on the checked-out branch.
      if (model.snap.repo?.headBranch != null) ...[
        MenuEntry(tr('Cherry-pick %lld commits', [oids.length]),
            () => model.send(FfiCommand.cherryPickCommits(oids: oids), andThen: model.clearCommitSelection)),
        MenuEntry(tr('Squash %lld commits…', [oids.length]),
            () => model.send(FfiCommand.planSquash(oids: oids), andThen: model.clearCommitSelection)),
        const MenuEntry.divider(),
      ],
      MenuEntry(tr('Copy commit SHAs'), () => model.copy(oids.join('\n'))),
    ];

List<MenuEntry> commitActionEntries(AppModel model, String oid, {bool rebase = true}) => [
      MenuEntry(tr('Checkout commit (detached)'),
          () => model.send(FfiCommand.checkoutCommit(oid: oid))),
      MenuEntry(tr('Create branch here…'), () => model.openSheet(NewBranchSheet(target: oid))),
      MenuEntry(tr('Create tag here…'), () => model.openSheet(NewTagSheet(target: oid))),
      MenuEntry(tr('New worktree here…'), () => model.openSheet(NewWorktreeSheet(from: oid))),
      if (rebase) ...rebaseOntoEntries(model, shortSha(oid), oid),
      MenuEntry(tr('Merge commit into %@', [_head(model)]),
          () => model.send(FfiCommand.mergeInto(rev: oid))),
      MenuEntry(tr('Cherry-pick commit'), () => model.send(FfiCommand.cherryPick(oid: oid))),
      MenuEntry(tr('Revert commit'), () => model.send(FfiCommand.revertCommit(oid: oid))),
      MenuEntry(tr('Reset current branch to here…'), () => model.openSheet(ResetSheet(oid)),
          destructive: true),
      const MenuEntry.divider(),
      MenuEntry(tr('Browse files at this commit'), () => model.browseFiles(FfiTreeSource.commit(oid: oid))),
      MenuEntry(tr('Copy commit SHA'), () => model.copy(oid)),
    ];

List<MenuEntry> branchMenuEntries(AppModel model, FfiBranch branch) {
  final head = _head(model);
  List<MenuEntry> visibility() {
    final hidden = model.snap.refFilter.hidden.contains(branch.fullRef);
    final soloed = model.snap.refFilter.solo.contains(branch.fullRef);
    return [
      MenuEntry(hidden ? tr('Show in graph') : tr('Hide from graph'),
          () => model.send(FfiCommand.setBranchesHidden(refs: [branch.fullRef], hidden: !hidden))),
      MenuEntry(soloed ? tr('Stop soloing') : tr('Solo in graph'),
          () => model.send(FfiCommand.toggleSolo(fullRef: branch.fullRef))),
    ];
  }

  final elsewhere = model.refs.worktrees.where((w) => w.branch == branch.name && !w.current).firstOrNull;
  return [
    if (branch.kind == FfiBranchKind.local) ...[
      if (elsewhere != null)
        MenuEntry(tr('Open worktree %@', [lastPathComponent(elsewhere.path)]), () => model.open(elsewhere.path))
      else if (!branch.isHead) ...[
        MenuEntry(tr('Checkout %@', [branch.name]),
            () => model.send(FfiCommand.switchBranch(name: branch.name))),
        MenuEntry(tr('New worktree…'), () => model.openSheet(NewWorktreeSheet(branch: branch.name))),
      ],
      if (!branch.isHead) ...[
        MenuEntry(tr('Merge %@ into %@', [branch.name, head]),
            () => model.send(FfiCommand.mergeInto(rev: branch.name))),
        if (branch.target != null) ...rebaseOntoEntries(model, branch.name, branch.target!),
      ],
      MenuEntry(tr('Pull %@', [branch.name]), () => startTransfer(model, FfiCommand.pullBranch(name: branch.name))),
      MenuEntry(tr('Push %@', [branch.name]), () => startTransfer(model, FfiCommand.pushBranch(name: branch.name))),
      if (model.snap.pulls != null)
        MenuEntry(tr('Create pull request…'), () => model.openSheet(CreatePullSheet(source: branch.name))),
      if (!branch.isHead) ...[
        ...visibility(),
        MenuEntry(tr('Delete branch…'),
            () => model.openConfirm(DeleteBranchConfirm(branch.name)),
            destructive: true),
      ],
    ] else ...[
      MenuEntry(tr('Checkout %@', [localNameForRemote(remote: branch.name)]),
          () => model.send(FfiCommand.checkoutRemote(name: branch.name))),
      if (branch.target != null)
        MenuEntry(tr('Checkout %@ (detached)', [branch.name]),
            () => model.send(FfiCommand.checkoutCommit(oid: branch.target!))),
      MenuEntry(tr('Merge %@ into %@', [branch.name, head]),
          () => model.send(FfiCommand.mergeInto(rev: branch.name))),
      if (branch.target != null) ...rebaseOntoEntries(model, branch.name, branch.target!),
      if (model.snap.pulls != null && branch.name.startsWith(forgePrefix(model)))
        MenuEntry(tr('Create pull request…'),
            () => model.openSheet(CreatePullSheet(source: branch.name.substring(forgePrefix(model).length)))),
      ...visibility(),
    ],
    if (branch.target != null) ...[
      const MenuEntry.divider(),
      ...commitActionEntries(model, branch.target!, rebase: false),
    ],
  ];
}

List<MenuEntry> stashMenuEntries(AppModel model, FfiStash stash) => [
      MenuEntry(tr('Pop stash'),
          () => model.send(FfiCommand.applyStash(index: stash.index, oid: stash.oid, pop: true))),
      MenuEntry(tr('Apply stash (keep it)'),
          () => model.send(FfiCommand.applyStash(index: stash.index, oid: stash.oid, pop: false))),
      MenuEntry(tr('Drop stash…'),
          () => model.openConfirm(DropStashConfirm(index: stash.index, oid: stash.oid)),
          destructive: true),
    ];

List<MenuEntry> worktreeMenuEntries(AppModel model, FfiWorktree worktree) => [
      if (!worktree.current && !worktree.prunable)
        MenuEntry(tr('Open worktree'), () => model.open(worktree.path)),
      MenuEntry(tr('Copy path'), () => model.copy(worktree.path)),
      if (model.refs.worktrees.any((w) => w.prunable))
        MenuEntry(tr('Prune missing worktrees'), () => model.send(const FfiCommand.pruneWorktrees())),
      if (worktree.name != null && !worktree.current) ...[
        const MenuEntry.divider(),
        MenuEntry(tr('Remove worktree…'), () => model.openSheet(RemoveWorktreeSheet(worktree)), destructive: true),
      ],
    ];

/// A workspace of the rail: its settings, its place in the rail, deleting it.
List<MenuEntry> workspaceMenuEntries(AppModel model, int index, String name, int count) => [
      MenuEntry(tr('Workspace Settings…'), () => model.openSheet(WorkspaceSettingsSheet(index))),
      const MenuEntry.divider(),
      if (index > 0) MenuEntry(tr('Move Up'), () => model.moveWorkspace(index, index - 1)),
      if (index < count - 1) MenuEntry(tr('Move Down'), () => model.moveWorkspace(index, index + 1)),
      const MenuEntry.divider(),
      if (count > 1)
        MenuEntry(tr('Delete Workspace…'), () => model.openConfirm(DeleteWorkspaceConfirm(index, name)),
            destructive: true),
    ];
