/// The source list. On the repo screen: the open repository (a switcher to
/// the workspace's other repositories and to the other workspaces), then its
/// refs — branches, remotes, tags, stashes — as flat sections. On the
/// overview: the workspace's repositories with their state. Overview and
/// Settings sit at the bottom.
library;

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';

import '../bridge.dart';
import '../core_text.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'file_row.dart';
import 'menus.dart';
import 'pressable.dart';
import 'rows.dart';
import 'workspace_look.dart';

/// The sidebar column: workspace switcher on top, the scrolling source list,
/// the Settings / refresh-mode footer at the bottom.
class Sidebar extends StatefulWidget {
  const Sidebar({super.key});

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  static const _tagPreview = 8;
  bool _branchesOpen = true;
  bool _remotesOpen = true;
  bool _tagsOpen = false;
  bool _stashesOpen = false;
  bool _worktreesOpen = false;

  /// The branch trees, built once per list of branches (they are sorted
  /// naturally, which isn't cheap on a big repository).
  List<FfiBranch>? _treesOf;
  List<TreeNode> _localTree = const [];
  List<TreeNode> _remoteTree = const [];

  void _buildTrees(List<FfiBranch> branches) {
    if (identical(branches, _treesOf)) return;
    _treesOf = branches;
    _localTree = buildTree([for (final b in branches) if (b.kind == FfiBranchKind.local) b]);
    _remoteTree = buildTree([for (final b in branches) if (b.kind == FfiBranchKind.remote) b]);
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    // What the list shows: the refs (each kept while its revision holds) or
    // the workspace's repositories. The rows follow their own state.
    final (onRepo, _, _, _, _, _, _, _) = AppScope.select(context, (m) {
      final snap = m.snap;
      return snap.repo != null && m.view != FfiView.overview
          ? (
              true,
              snap.repo!.path,
              m.refs.branches,
              m.refs.tags,
              m.refs.stashes,
              m.status.staged.isNotEmpty || m.status.unstaged.isNotEmpty,
              m.tagsExpanded,
              Set.of(m.toggledFolders),
            )
          : (false, snap.repo?.path, snap.repo?.name, snap.overview, null, false, false, null);
    });
    final snap = model.snap;
    final openRepo = snap.repo;
    final openInWorkspace = openRepo != null && snap.overview.any((r) => model.isOpen(r.path));

    final rows = <Widget>[
      if (onRepo)
        ..._refSections(context, model)
      else ...[
        _SectionHeader(title: tr('Repositories'), trailing: const AddRepoMenu()),
        if (snap.overview.isEmpty && openRepo == null) _Placeholder(tr('No repositories yet')),
        for (final row in snap.overview) RepoRow(key: ValueKey('repo:${row.path}'), row: row),
        // A repository opened from outside the workspace (recent, clone…).
        if (openRepo != null && !openInWorkspace)
          RepoRow(
            key: ValueKey('repo:${openRepo.path}'),
            row: FfiOverviewRow(path: openRepo.path, name: openRepo.name, pullable: false),
            inWorkspace: false,
          ),
      ],
    ];

    return Column(children: [
      // macOS: the window's traffic lights sit over the top of the sidebar
      // (the title bar is transparent, see MainFlutterWindow.swift).
      if (Theme.of(context).platform == TargetPlatform.macOS) const SizedBox(height: 36),
      const RepoSwitcher(),
      // Repositories ↔ a repository's refs, and one repository's refs to
      // another's: a cross-fade, not a swap.
      Expanded(
        child: ViewSwitcher(
          duration: Motion.fast,
          // One flat lazy list: the rows of folded sections aren't built,
          // nor are the ones scrolled out of view.
          child: ListView.builder(
            key: ValueKey(onRepo ? 'refs:${openRepo!.path}' : 'repositories'),
            padding: const EdgeInsets.only(bottom: 8),
            itemCount: rows.length,
            itemBuilder: (_, i) => rows[i],
          ),
        ),
      ),
      const _Footer(),
    ]);
  }

  // MARK: Refs of the open repository

  /// Branches, remotes, tags and stashes as collapsible sub-sections, all
  /// rows of one flat list (a folded section has none).
  List<Widget> _refSections(BuildContext context, AppModel model) {
    _buildTrees(model.refs.branches);
    final remoteCount = {for (final b in model.refs.branches) if (b.kind == FfiBranchKind.remote) _remoteOf(b)}.length;
    final localCount = model.refs.branches.where((b) => b.kind == FfiBranchKind.local).length;
    final dirty = model.status.staged.isNotEmpty || model.status.unstaged.isNotEmpty;
    final tags = model.refs.tags;
    final shownTags = model.tagsExpanded ? tags : tags.take(_tagPreview).toList();
    final linkedWorktrees = model.refs.worktrees.where((w) => w.name != null).length;

    return [
      _SubHeader(
        title: tr('Branches'),
        count: localCount,
        expanded: _branchesOpen,
        onToggle: () => setState(() => _branchesOpen = !_branchesOpen),
        trailing: _HeaderButton(
          icon: Icons.add,
          tooltip: tr('New branch'),
          onPressed: () => model.openSheet(const NewBranchSheet()),
        ),
      ),
      if (_branchesOpen) ...[
        if (localCount == 0) _Placeholder(tr('No branches yet')),
        ...BranchTree(nodes: _localTree, section: 'L', remote: false).rows(model),
      ],
      if (remoteCount > 0) ...[
        _SubHeader(
          title: tr('Remotes'),
          count: remoteCount,
          expanded: _remotesOpen,
          onToggle: () => setState(() => _remotesOpen = !_remotesOpen),
        ),
        if (_remotesOpen) ...BranchTree(nodes: _remoteTree, section: 'R', remote: true).rows(model),
      ],
      if (tags.isNotEmpty) ...[
        _SubHeader(
          title: tr('Tags'),
          count: tags.length,
          expanded: _tagsOpen,
          onToggle: () => setState(() => _tagsOpen = !_tagsOpen),
        ),
        if (_tagsOpen) ...[
          for (final tag in shownTags) _TagRow(key: ValueKey('tag:${tag.name}'), tag: tag),
          if (tags.length > _tagPreview)
            Padding(
              padding: const EdgeInsets.only(left: 16 + 8, top: 2, bottom: 2),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _LinkButton(
                  text: model.tagsExpanded ? tr('Show less') : tr('Show %lld more', [tags.length - _tagPreview]),
                  onTap: () {
                    model.tagsExpanded = !model.tagsExpanded;
                    model.changed();
                  },
                ),
              ),
            ),
        ],
      ],
      _SubHeader(
        title: tr('Stashes'),
        count: model.refs.stashes.length,
        expanded: _stashesOpen,
        onToggle: () => setState(() => _stashesOpen = !_stashesOpen),
        trailing: _HeaderButton(
          icon: Icons.add,
          tooltip: tr('Stash changes'),
          onPressed: dirty ? () => model.openSheet(const NewStashSheet()) : null,
        ),
      ),
      if (_stashesOpen) ...[
        if (model.refs.stashes.isEmpty) _Placeholder(tr('No stashes')),
        for (final stash in model.refs.stashes) StashRow(key: ValueKey('stash:${stash.oid}'), stash: stash),
      ],
      _SubHeader(
        title: tr('Worktrees'),
        count: linkedWorktrees,
        expanded: _worktreesOpen,
        onToggle: () => setState(() => _worktreesOpen = !_worktreesOpen),
        trailing: _HeaderButton(
          icon: Icons.add,
          tooltip: tr('New worktree'),
          onPressed: () => model.openSheet(const NewWorktreeSheet()),
        ),
      ),
      if (_worktreesOpen) ...[
        if (linkedWorktrees == 0)
          _Placeholder(tr('No linked worktrees'))
        else
          for (final w in model.refs.worktrees) WorktreeRow(key: ValueKey('worktree:${w.path}'), worktree: w),
      ],
      const SizedBox(height: 6),
    ];
  }

  /// A remote branch's remote (its first path component).
  static String _remoteOf(FfiBranch b) => b.name.split('/').first;
}

/// Branch names split on `/` into folders (a remote's name is its top folder).
/// Each level lists its folders first, then its branches, both alphabetically.
List<TreeNode> buildTree(List<FfiBranch> branches) {
  final root = <TreeNode>[];
  for (final b in branches) {
    _insert(b, b.name.split('/').where((p) => p.isNotEmpty).toList(), '', root);
  }
  return _sorted(root);
}

List<TreeNode> _sorted(List<TreeNode> nodes) {
  for (final node in nodes) {
    node.children = _sorted(node.children);
  }
  return nodes
    ..sort((a, b) {
      final aFolder = a.branch == null, bFolder = b.branch == null;
      if (aFolder != bFolder) return aFolder ? -1 : 1;
      return naturalCompare(a.name, b.name);
    });
}

void _insert(FfiBranch b, List<String> parts, String prefix, List<TreeNode> nodes) {
  if (parts.isEmpty) return;
  final first = parts.first;
  if (parts.length == 1) {
    nodes.add(TreeNode(id: b.fullRef, name: first, branch: b));
    return;
  }
  final path = prefix.isEmpty ? first : '$prefix/$first';
  final rest = parts.sublist(1);
  for (final node in nodes) {
    if (node.branch == null && node.name == first) {
      _insert(b, rest, path, node.children);
      return;
    }
  }
  final folder = TreeNode(id: 'folder:$path', name: first);
  _insert(b, rest, path, folder.children);
  nodes.add(folder);
}

/// Finder-like ordering (`localizedStandardCompare`): case-insensitive, digit
/// runs compared by value.
int naturalCompare(String a, String b) {
  final x = a.toLowerCase(), y = b.toLowerCase();
  var i = 0, j = 0;
  bool digit(int c) => c >= 0x30 && c <= 0x39;
  while (i < x.length && j < y.length) {
    final cx = x.codeUnitAt(i), cy = y.codeUnitAt(j);
    if (digit(cx) && digit(cy)) {
      var ei = i, ej = j;
      while (ei < x.length && digit(x.codeUnitAt(ei))) {
        ei++;
      }
      while (ej < y.length && digit(y.codeUnitAt(ej))) {
        ej++;
      }
      final nx = BigInt.parse(x.substring(i, ei)), ny = BigInt.parse(y.substring(j, ej));
      final c = nx.compareTo(ny);
      if (c != 0) return c;
      i = ei;
      j = ej;
      continue;
    }
    if (cx != cy) return cx.compareTo(cy);
    i++;
    j++;
  }
  final rest = (x.length - i).compareTo(y.length - j);
  return rest != 0 ? rest : a.compareTo(b);
}

/// Section titles: small capitals, tracked out.
TextStyle _headerStyle(BuildContext context) =>
    TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: tertiary(context));

/// A section title ("Repositories"), with an accessory (add button).
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 16, right: 14, top: 10, bottom: 4),
        child: SizedBox(
          height: 22,
          child: Row(children: [
            Expanded(
              child: Text(
                title.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _headerStyle(context),
              ),
            ),
            ?trailing,
          ]),
        ),
      );
}

/// A collapsible section of the open repository (Branches, Remotes…): its
/// title, an optional accessory at the trailing edge, and — only while it is
/// folded — a chevron and how many items it hides.
class _SubHeader extends StatelessWidget {
  const _SubHeader({
    required this.title,
    required this.count,
    required this.expanded,
    required this.onToggle,
    this.trailing,
  });
  final String title;
  final int count;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Pressable(
          onTap: onToggle,
          radius: 4,
          child: Padding(
            // The title lines up with the rows' icons, the accessory with
            // their trailing figures.
            padding: const EdgeInsets.only(left: 16, right: 14, top: 14, bottom: 2),
            child: SizedBox(
              height: 22,
              child: Row(children: [
                Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _headerStyle(context),
                ),
                // How many items it holds; folded, a chevron says they're hidden.
                const SizedBox(width: 6),
                Text('$count', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: tertiary(context))),
                if (!expanded) ...[
                  const SizedBox(width: 1),
                  Icon(Icons.chevron_right, size: 13, color: tertiary(context)),
                ],
                const Spacer(),
                ?trailing,
              ]),
            ),
          ),
      );
}

/// A small icon button in a section header.
class _HeaderButton extends StatelessWidget {
  const _HeaderButton({required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Icon(
              icon,
              size: 14,
              color: onPressed == null ? tertiary(context).withValues(alpha: 0.4) : tertiary(context),
            ),
          ),
        ),
      );
}

/// Dimmed text for an empty section, indented like its rows.
class _Placeholder extends StatelessWidget {
  const _Placeholder(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 4, bottom: 4),
        child: Text(text, style: TextStyle(fontSize: 12.5, color: tertiary(context))),
      );
}

/// Accent-colored text acting as a link.
class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        radius: 3,
        behavior: HitTestBehavior.deferToChild,
        child: Text(text, style: TextStyle(fontSize: 12.5, color: accent(context))),
      );
}

/// A tag: click reveals its commit; the menu pushes or deletes it, or acts on the commit.
class _TagRow extends StatelessWidget {
  const _TagRow({super.key, required this.tag});
  final FfiTag tag;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    return SidebarTile(
      onTap: () => model.reveal(tag.oid),
      onSecondaryTapDown: (d) => showContextMenu(context, d.globalPosition, [
        MenuEntry(tr('Push tag'), () => model.send(FfiCommand.pushTag(name: tag.name))),
        MenuEntry(tr('Delete tag…'), () => model.openConfirm(DeleteTagConfirm(tag.name)),
            destructive: true),
        const MenuEntry.divider(),
        ...commitActionEntries(model, tag.oid),
      ]),
      builder: (context, _) => Row(children: [
        Icon(Icons.sell_outlined, size: 14, color: tertiary(context)),
        const SizedBox(width: 8),
        Expanded(child: Text(tag.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }
}

/// Files, Pull requests and Actions (repo open), Overview (repos needing attention); "Polling" when the watcher failed.
class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (overview, files, pulls, actions, onRepo, attention, polling) = AppScope.select(
      context,
      (m) => (
        m.view == FfiView.overview || m.snap.repo == null,
        m.view == FfiView.files && m.snap.repo != null,
        m.view == FfiView.pullRequests && m.snap.repo != null,
        m.view == FfiView.actions && m.snap.repo != null,
        m.snap.repo != null,
        m.attentionCount,
        !m.snap.watcherOk && m.snap.repo != null,
      ),
    );
    Widget row(IconData icon, String label, {bool selected = false, Widget? trailing, required VoidCallback onTap}) =>
        SidebarTile(
          selected: selected,
          onTap: onTap,
          builder: (context, _) => SizedBox(
            height: 20,
            child: Row(children: [
              Icon(icon, size: 15, color: selected ? accent(context) : tertiary(context)),
              const SizedBox(width: 9),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ?trailing,
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (polling)
          Tooltip(
            message: tr('Live refresh unavailable — polling instead'),
            child: Padding(
              padding: const EdgeInsets.only(left: 18, right: 14, bottom: 6),
              child: Row(children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(color: Palette.warn, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text(tr('Polling'), style: TextStyle(fontSize: 11.5, color: tertiary(context))),
              ]),
            ),
          ),
        // A second click goes back to the graph.
        if (onRepo) ...[
          row(Icons.folder_copy_outlined, tr('Files'),
              selected: files, onTap: () => model.setView(files ? FfiView.history : FfiView.files)),
          row(Icons.merge_type, tr('Pull requests'),
              selected: pulls, onTap: () => model.setView(pulls ? FfiView.history : FfiView.pullRequests)),
          row(Icons.play_circle_outline, tr('Actions'),
              selected: actions, onTap: () => model.setView(actions ? FfiView.history : FfiView.actions)),
        ],
        row(Icons.dashboard_outlined, tr('Overview'),
            selected: overview,
            trailing: attention > 0 ? CountBadge('$attention', color: warnText(context)) : null,
            onTap: () => model.setView(FfiView.overview)),
      ]),
    );
  }
}

/// What the sidebar is about: on the repo screen the open repository, with a
/// menu of the workspace's repositories (each with its state); on the
/// overview the workspace, with a menu to manage it (the rail switches).
class RepoSwitcher extends StatefulWidget {
  const RepoSwitcher({super.key});

  @override
  State<RepoSwitcher> createState() => _RepoSwitcherState();
}

class _RepoSwitcherState extends State<RepoSwitcher> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    // The titles; the menu reads the model when it opens.
    AppScope.select(
      context,
      (m) => (
        m.snap.repo != null && m.view != FfiView.overview,
        m.snap.repo?.name,
        [for (final w in m.snap.workspaces) (w.name, w.repos.length)],
        WorkspaceLook.of(m.snap.workspaces.elementAtOrNull(m.snap.activeWorkspace)),
        m.snap.activeWorkspace,
        m.attentionCount,
      ),
    );
    final snap = model.snap;
    final workspaces = snap.workspaces;
    final active = snap.activeWorkspace;
    final current = active < workspaces.length ? workspaces[active] : null;
    final scheme = Theme.of(context).colorScheme;
    final repo = snap.repo;
    final onRepo = repo != null && model.view != FfiView.overview;
    final n = current?.repos.length ?? 0;
    final toSync = model.attentionCount;
    final count = repositoryCount(n);
    final workspace = current?.name ?? 'Squirken';

    return Padding(
      padding: const EdgeInsets.only(left: 12, right: 12, top: 12, bottom: 4),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: PopupMenuButton<String>(
          tooltip: onRepo ? tr('Switch repository') : tr('Workspace'),
          position: PopupMenuPosition.under,
          constraints: const BoxConstraints(minWidth: 260, maxWidth: 460),
          popUpAnimationStyle: menuAnimation,
          onSelected: (v) {
            if (v.startsWith('repo:')) {
              final path = v.substring(5);
              model.isOpen(path) ? model.setView(FfiView.history) : model.open(path);
            } else {
              switch (v) {
                case 'add':
                  model.pickRepository();
                case 'settings':
                  model.openSheet(WorkspaceSettingsSheet(active));
                case 'delete':
                  model.openConfirm(DeleteWorkspaceConfirm(active, current?.name ?? ''));
              }
            }
          },
          // Cloning, scanning a folder… are on the overview and in the palette.
          itemBuilder: (context) => onRepo
              ? [
                  for (final row in model.snap.overview)
                    MenuRow<String>(
                      value: 'repo:${row.path}',
                      label: row.name,
                      checked: model.isOpen(row.path),
                      trailing: repoState(context, row),
                    ),
                  if (model.snap.overview.isNotEmpty) const MenuSeparator(),
                  MenuRow<String>(value: 'add', label: tr('Add Repository…'), indent: true),
                ]
              : [
                  MenuRow<String>(value: 'settings', label: tr('Workspace Settings…')),
                  MenuRow<String>(
                    value: 'delete',
                    label: tr('Delete Workspace…'),
                    destructive: true,
                    enabled: workspaces.length > 1,
                  ),
                ],
          child: AnimatedContainer(
            duration: Motion.hover(context, _hovered),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Color.alphaBlend(_hovered ? hoverColor(context) : Colors.transparent,
                  Theme.of(context).brightness == Brightness.dark ? scheme.surfaceContainerHigh : scheme.surface),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: separator(context)),
            ),
            child: Row(children: [
              onRepo
                  ? MonogramTile(repo.name)
                  : WorkspaceBadge(workspace, look: WorkspaceLook.of(current)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    onRepo ? repo.name : workspace,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: -0.1, color: scheme.onSurface),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    onRepo
                        ? '$workspace · $count'
                        : toSync > 0
                            ? tr('%@ · %lld to sync', [count, toSync])
                            : count,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: tertiary(context)),
                  ),
                ]),
              ),
              const SizedBox(width: 4),
              Icon(Icons.unfold_more, size: 16, color: tertiary(context)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A rounded tile with a name's first letter in a lane color picked from the name, unless `color` / `child` replace them.
class MonogramTile extends StatelessWidget {
  const MonogramTile(this.name, {super.key, this.size = 30, this.radius = 8, this.color, this.child});
  final String name;
  final double size;
  final double radius;
  final Color? color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = AppScope.read(context).laneColors;
    final color = this.color ?? (colors.isEmpty ? accent(context) : colors[nameHash(name) % colors.length]);
    return AnimatedContainer(
      duration: Motion.of(context, Motion.fast),
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, 0.18)!, color],
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child ??
          Text(monogramLetter(name),
              style: TextStyle(
                  fontSize: size * 14 / 30,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onPrimary,
                  height: 1)),
    );
  }
}

String monogramLetter(String name) => name.isEmpty ? '?' : name.characters.first.toUpperCase();

/// A repository's state as small figures: conflicts (or an operation in
/// progress), behind, ahead, changes — nothing when it is clean.
List<Widget> repoState(BuildContext context, FfiOverviewRow row) {
  final s = row.summary;
  final error = row.error;
  const figures = [FontFeature.tabularFigures()];
  TextStyle count(Color c) => TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c, fontFeatures: figures);
  if (s == null) {
    return [
      if (error != null)
        Tooltip(message: CoreText.translate(error), child: Icon(Icons.error_outline, size: 14, color: secondary(context))),
    ];
  }
  return [
    if (s.conflicts > 0)
      CountBadge(s.conflicts == 1 ? tr('1 conflict') : tr('%u conflicts', [s.conflicts]), color: Palette.remove)
    else if (s.operation != null)
      Tooltip(
        message: CoreText.translate(s.operation!),
        child: const Icon(Icons.warning_rounded, size: 14, color: Palette.remove),
      ),
    if (s.behind > 0) ...[const SizedBox(width: 4), Text('↓${s.behind}', style: count(accent(context)))],
    if (s.ahead > 0) ...[const SizedBox(width: 4), Text('↑${s.ahead}', style: count(Palette.add))],
    if (s.changes > 0 && s.conflicts == 0) ...[
      const SizedBox(width: 6),
      Tooltip(
        message: s.changes == 1 ? tr('1 change') : tr('%u changes', [s.changes]),
        child: CountBadge('${s.changes}', color: warnText(context)),
      ),
    ],
  ];
}

/// Add / clone / scan, from the Repositories header (an icon) or the
/// overview's header (`showLabel`: a bordered "Add repository…" button).
class AddRepoMenu extends StatelessWidget {
  const AddRepoMenu({super.key, this.showLabel = false});
  final bool showLabel;

  static const _add = 0, _clone = 1, _scan = 2;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    const itemStyle = TextStyle(fontSize: 13);
    return PopupMenuButton<int>(
      tooltip: showLabel ? '' : tr('Add repositories'),
      position: PopupMenuPosition.under,
      constraints: menuConstraints,
      popUpAnimationStyle: menuAnimation,
      onSelected: (v) {
        switch (v) {
          case _add:
            model.pickRepository();
          case _clone:
            model.openSheet(const CloneSheet());
          case _scan:
            model.scanFolder();
        }
      },
      itemBuilder: (_) => [
        MenuRow<int>(value: _add, label: tr('Add Repository…')),
        MenuRow<int>(value: _clone, label: tr('Clone Repository…')),
        MenuRow<int>(value: _scan, label: tr('Scan Folder for Repositories…')),
      ],
      child: showLabel
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border.all(color: separator(context)),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add, size: 15, color: secondary(context)),
                const SizedBox(width: 6),
                Text(tr('Add repository…'), style: itemStyle.copyWith(fontWeight: FontWeight.w500)),
              ]),
            )
          : Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.add, size: 15, color: tertiary(context)),
            ),
    );
  }
}

/// A workspace repository: folder, name and current branch, then its state
/// (conflicts, behind, ahead, changes). A click opens it (or brings back its
/// graph). `inWorkspace: false` for a repository opened from elsewhere (no
/// "Remove from Workspace").
class RepoRow extends StatelessWidget {
  const RepoRow({super.key, required this.row, this.inWorkspace = true});
  final FfiOverviewRow row;
  final bool inWorkspace;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (open, selected, openHead) = AppScope.select(context, (m) {
      final open = m.isOpen(row.path);
      return (open, open && m.view != FfiView.overview, open ? m.snap.repo?.headBranch : null);
    });
    final s = row.summary;
    // The open repository's own HEAD is fresher than its workspace summary.
    final branch = open
        ? (openHead ?? tr('detached'))
        : s == null
            ? null
            : (s.headBranch ?? (s.detached ? tr('detached') : null));
    return SidebarTile(
      selected: selected,
      onTap: () => open ? model.setView(FfiView.history) : model.open(row.path),
      onSecondaryTapDown: (d) =>
          showContextMenu(context, d.globalPosition, repoMenuEntries(model, row.path, inWorkspace: inWorkspace)),
      builder: (context, _) => SizedBox(
        height: 38,
        child: Row(children: [
          Icon(open ? Icons.folder_open : Icons.folder_outlined, size: 16,
              color: open ? accent(context) : tertiary(context)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w500)),
                if (branch != null)
                  Text(branch,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, height: 1.3, color: tertiary(context))),
              ],
            ),
          ),
          const SizedBox(width: 4),
          ...repoState(context, row),
        ]),
      ),
    );
  }
}

/// A repository's menu (sidebar row and overview table); `inWorkspace`
/// offers removing it from the active workspace.
List<MenuEntry> repoMenuEntries(AppModel model, String path, {bool inWorkspace = true}) => [
      MenuEntry(tr('Open'), () => model.open(path)),
      MenuEntry(revealLabel(), () => revealInFileManager(path)),
      if (inWorkspace) ...[
        const MenuEntry.divider(),
        MenuEntry(tr('Remove from Workspace'),
            () => model.send(FfiCommand.removeRepoFromWorkspace(path: path)),
            destructive: true),
      ],
    ];

/// "Reveal in Finder", "Show in Explorer" or "Show in File Manager".
String revealLabel() => Platform.isMacOS
    ? tr('Reveal in Finder')
    : Platform.isWindows
        ? tr('Show in Explorer')
        : tr('Show in File Manager');

/// Shows `path` in the platform's file manager (Finder's "reveal"); does
/// nothing when there is none to run.
Future<void> revealInFileManager(String path) async {
  try {
    if (Platform.isMacOS) {
      await Process.run('open', ['-R', path]);
    } else if (Platform.isWindows) {
      await Process.run('explorer', ['/select,', path.replaceAll('/', r'\')]);
    } else {
      await Process.run('xdg-open', [Directory(path).parent.path]);
    }
  } catch (_) {
    // Nothing to reveal with: ignore.
  }
}

/// The absolute path of `rel` (relative to the open repo), if one is open.
String? repoFilePath(AppModel model, String rel) {
  final root = model.snap.repo?.path;
  if (root == null) return null;
  return root.endsWith('/') || root.endsWith(r'\') ? '$root$rel' : '$root/$rel';
}

/// Shows `rel` (relative to the open repo) in the platform's file manager.
void revealRepoFile(AppModel model, String rel) {
  if (repoFilePath(model, rel) case final path?) revealInFileManager(path);
}
