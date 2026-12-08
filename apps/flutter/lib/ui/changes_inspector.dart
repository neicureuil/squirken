/// The changes in progress (the WIP row), in two sections, each foldable:
/// what is left to stage (Unstaged), then what is staged (Staged) — a partly
/// staged file is in both, each row showing its side's diff. The checkbox or
/// a double click moves a file to the other section, a click pushes its diff
/// into the center column, the hover "…" or a right-click opens the file's
/// menu; ⌘-click / ⇧-click pick several. The composer is pinned below.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import '../model/file_tree.dart';
import 'file_row.dart';
import 'file_tree_view.dart';
import 'menus.dart';
import 'pressable.dart';
import 'sidebar.dart' show revealInFileManager, revealLabel;

class ChangesInspector extends StatelessWidget {
  const ChangesInspector({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    // The lists follow the status and the folded sections (each row follows
    // its own state).
    AppScope.select(context, (m) => (m.snap.status, m.foldersRev));
    final (unstaged, staged) = model.changeSides();
    final empty = unstaged.isEmpty && staged.isEmpty;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 12, 4),
        child: Row(children: [
          Expanded(
            child: Text(tr('Changes'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
          if (!empty) const FileListToggle(),
        ]),
      ),
      if (empty)
        Expanded(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: Text(tr('No changes'), style: TextStyle(fontSize: 12.5, color: faintText(context))),
            ),
          ),
        )
      else
        Expanded(
          // One scroll for both sections; their rows stay lazy.
          child: CustomScrollView(slivers: [
            ..._section(context, model, staged: false, items: unstaged),
            ..._section(context, model, staged: true, items: staged),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
          ]),
        ),
      DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: separator(context)))),
        child: const Composer(),
      ),
    ]);
  }

  /// One side of the changes: its header (fold chevron, title, count,
  /// "Stage all" / "Unstage all"), then — unless folded — its files, or a
  /// line saying it is empty.
  List<Widget> _section(BuildContext context, AppModel model,
      {required bool staged, required List<ChangeItem> items}) {
    final listKey = staged ? AppModel.stagedListKey : AppModel.unstagedListKey;
    // A whole folder (tree view) moves every file of this side under it.
    void moveFolder(TreeNode<ChangeItem> folder) => model.setStaged([for (final i in folder.files) i.request], !staged);
    final move = staged ? tr('Unstage') : tr('Stage');
    final folded = model.foldedChangeSections.contains(listKey);
    return [
      SliverToBoxAdapter(
        child: _SectionHeader(
          title: staged ? tr('Staged') : tr('Unstaged'),
          count: items.length,
          expanded: !folded,
          onToggle: () => model.toggleChangeSection(listKey),
          action: items.isEmpty ? null : (staged ? tr('Unstage all') : tr('Stage all')),
          onAction: () => model.send(staged ? const FfiCommand.unstageAll() : const FfiCommand.stageAll()),
        ),
      ),
      if (folded)
        const SliverToBoxAdapter(child: SizedBox.shrink())
      else if (items.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 6),
            child: Text(
              staged ? tr('Nothing staged yet') : tr('Everything is staged'),
              style: TextStyle(fontSize: 12, color: faintText(context)),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          sliver: FileListView.sliver(fileListRows<ChangeItem>(
            context,
            items: items,
            pathOf: (i) => i.path,
            listKey: listKey,
            fileRow: (item, depth, showFolder) => _ChangeRow(
                key: ValueKey('$listKey:${item.path}'), item: item, depth: depth, showFolder: showFolder),
            folderLeading: (folder) => StageBox(on: staged, help: move, onTap: () => moveFolder(folder)),
            folderMenu: (folder, at) => showContextMenu(context, at, [MenuEntry(move, () => moveFolder(folder))]),
          )),
        ),
    ];
  }
}

/// The header of a section of the changes: a chevron and its title in small
/// capitals (a click shows / hides its files), how many files it holds, and
/// a link that moves them all to the other side.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.expanded,
    required this.onToggle,
    required this.action,
    required this.onAction,
  });
  final String title;
  final int count;
  final bool expanded;
  final VoidCallback onToggle;
  final String? action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final faint = faintText(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 2),
      child: SizedBox(
        height: 24,
        child: Row(children: [
          Expanded(
            child: Pressable(
              onTap: onToggle,
              label: expanded ? tr('Hide') : tr('Show'),
              radius: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(children: [
                  AnimatedRotation(
                    turns: expanded ? 0.25 : 0,
                    duration: Motion.of(context, Motion.fast),
                    curve: Motion.enter,
                    child: Icon(Icons.chevron_right, size: 14, color: faint),
                  ),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: faint)),
                  ),
                  const SizedBox(width: 6),
                  Text('$count',
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: faint,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ]),
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), _Link(label: action!, onTap: onAction, size: 11.5)],
        ]),
      ),
    );
  }
}

/// Pops `entries` under `anchor`'s bottom-left corner.
void _menuBelow(BuildContext anchor, List<MenuEntry> entries) {
  final box = anchor.findRenderObject()! as RenderBox;
  showContextMenu(anchor, box.localToGlobal(Offset(0, box.size.height)), entries);
}

/// One file of the changes: its checkbox, name, and on hover the discard
/// and "…" buttons.
class _ChangeRow extends StatelessWidget {
  const _ChangeRow({super.key, required this.item, this.depth = 0, this.showFolder = true});
  final ChangeItem item;
  final int depth;
  final bool showFolder;

  @override
  Widget build(BuildContext context) {
    final request = item.request;
    final path = item.path;
    final conflicted = item.conflicted;
    // A row holds one side: ticking an unstaged file stages it, unticking a
    // staged one unstages it.
    final stage = item.staged == null;
    final (selected, active, cursor) = AppScope.select(
      context,
      (m) => (m.isFileSelected(request), m.isChangeOpen(request), m.isFileCursor(request)),
    );
    AppModel m() => AppScope.read(context);
    void resolve() => m().send(FfiCommand.showConflict(path: path));
    // On one of several picked files, every action takes them all
    // (conflicted ones are left to the resolver).
    void toggle() => m().setStaged(m().actingOn(request), stage);
    void discard() {
      final paths = [
        for (final r in m().actingOn(request))
          if (r is FfiDiffRequest_Unstaged && !m().isConflicted(r.path)) r.path,
      ];
      if (paths.isEmpty) return;
      m().openConfirm(paths.length == 1 ? DiscardFileConfirm(paths.first) : DiscardFilesConfirm(paths));
    }

    List<MenuEntry> menu() {
      final count = m().actingOn(request).length;
      return [
        if (count > 1) ...[
          stage
              ? MenuEntry(tr('Stage %lld files', [count]), toggle)
              : MenuEntry(tr('Unstage %lld files', [count]), toggle),
          MenuEntry(tr('Discard changes in %lld files…', [count]), discard, destructive: true),
        ] else if (conflicted) ...[
          MenuEntry(tr('Resolve…'), resolve),
          MenuEntry(tr('Mark resolved'), () => m().send(FfiCommand.markResolved(path: path))),
        ] else ...[
          if (item.unstaged != null) MenuEntry(tr('Stage'), toggle),
          if (item.staged != null)
            MenuEntry(tr('Unstage'),
                () => m().setStaged([FfiDiffRequest.staged(path: path)], false)),
          if (item.unstaged != null)
            MenuEntry(tr('Discard changes…'), discard, destructive: true),
        ],
        MenuEntry(revealLabel(), () => _reveal(m(), path)),
      ];
    }

    final more = _MoreButton(onTap: (anchor) => _menuBelow(anchor, menu()));
    return FileRow(
      path: path,
      change: item.change,
      active: active,
      selected: selected,
      cursor: cursor,
      depth: depth,
      showFolder: showFolder,
      leading: conflicted
          ? const SizedBox(
              width: 22,
              child: Icon(Icons.warning_rounded, size: 15, color: Palette.remove),
            )
          : StageBox(on: item.checked, help: stage ? tr('Stage') : tr('Unstage'), onTap: toggle),
      hoverTrailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (!conflicted && item.unstaged != null) ...[_DiscardButton(onTap: discard), const SizedBox(width: 4)],
        more,
      ]),
      trailing: conflicted
          ? OutlinedButton(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 22),
                textStyle: const TextStyle(fontSize: 11),
              ),
              onPressed: resolve,
              child: Text(tr('Resolve')),
            )
          : null,
      onTap: () => m().fileClicked(request),
      onDoubleTap: conflicted ? null : toggle,
      onSecondaryTapDown: (details) {
        if (!selected) m().clearFileSelection();
        showContextMenu(context, details.globalPosition, menu());
      },
    );
  }
}

/// Shows `rel` (relative to the open repo) in the platform's file manager.
void _reveal(AppModel model, String rel) {
  final root = model.snap.repo?.path;
  if (root == null) return;
  revealInFileManager(root.endsWith('/') || root.endsWith(r'\') ? '$root$rel' : '$root/$rel');
}

/// The staging checkbox in front of a working-tree file (`on` null: partly
/// staged, a dash).
class StageBox extends StatelessWidget {
  const StageBox({super.key, required this.on, required this.help, required this.onTap});
  final bool? on;
  final String help;

  /// Null: drawn only (a parent row toggles it).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = _box(context);
    if (onTap == null) return box;
    return Tooltip(
      message: help,
      child: Pressable(
        onTap: onTap,
        checked: on ?? false,
        mixed: on == null,
        label: help,
        radius: 5,
        child: box,
      ),
    );
  }

  // Drawn, not an icon swap: the box fills and its mark grows in.
  Widget _box(BuildContext context) => SizedBox(
              width: 22,
              height: 22,
              child: Center(
                child: AnimatedContainer(
                  duration: Motion.of(context, Motion.fast),
                  curve: Motion.enter,
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    color: accent(context).withValues(alpha: on == false ? 0 : 1),
                    border: Border.all(
                      color: on == false ? faintText(context) : accent(context),
                      width: 1.3,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: AnimatedSwitcher(
                    duration: Motion.of(context, Motion.fast),
                    switchInCurve: Motion.enter,
                    switchOutCurve: Motion.exit,
                    transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                    child: on == false
                        ? const SizedBox.shrink(key: ValueKey('off'))
                        : Icon(
                            on == null ? Icons.remove : Icons.check,
                            key: ValueKey(on),
                            size: 12,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                  ),
                ),
              ),
            );
}

/// Discard a file's changes (asks first) — shown while the row is hovered.
class _DiscardButton extends StatelessWidget {
  const _DiscardButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tr('Discard changes…'),
        child: Pressable(
          onTap: onTap,
          label: tr('Discard changes…'),
          radius: 4,
          child: Icon(Icons.undo, size: 14, color: secondary(context)),
        ),
      );
}

/// The trailing "…" of a file row: its menu, popped under the button.
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onTap});
  final void Function(BuildContext anchor) onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tr('More'),
        child: Pressable(
          onTap: () => onTap(context),
          label: tr('More'),
          radius: 4,
          child: SizedBox(
            width: 20,
            height: 20,
            child: Icon(Icons.more_horiz, size: 15, color: faintText(context)),
          ),
        ),
      );
}

/// A link-styled text button (`.buttonStyle(.link)`).
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap, this.size = 12});
  final String label;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        radius: 3,
        behavior: HitTestBehavior.deferToChild,
        child: Text(label, style: TextStyle(fontSize: size, fontWeight: FontWeight.w500, color: accent(context))),
      );
}

/// The commit message (with its first line's length), the amend toggle, the
/// identity, and the commit button — its label says what it will do (⌘↩,
/// Ctrl+↩ off macOS).
class Composer extends StatelessWidget {
  const Composer({super.key});

  /// The usual limit of a commit's first line.
  static const _subjectLimit = 72;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    // What the composer shows (not the rest of the snapshot).
    AppScope.select(
      context,
      (m) => (
        m.snap.ongoing?.op,
        m.snap.ongoing?.conflicts,
        m.snap.amend,
        m.snap.amendBase,
        m.snap.identity,
        m.snap.status,
        m.snap.repo?.headBranch,
      ),
    );
    final snap = model.snap;
    final ongoing = snap.ongoing;
    final scheme = Theme.of(context).colorScheme;
    final tertiary = faintText(context);
    final warn = warnText(context);
    final identityOk = _identityComplete(snap);
    final canCommit = _canCommit(snap);
    final mac = Theme.of(context).platform == TargetPlatform.macOS;

    void commit() {
      final m = AppScope.read(context);
      if (!_canCommit(m.snap)) return;
      m.send(FfiCommand.commit(message: m.commitMessage.text));
    }

    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: color, width: width),
        );

    return CallbackShortcuts(
      bindings: {
        SingleActivator(LogicalKeyboardKey.enter, meta: mac, control: !mac): commit,
        SingleActivator(LogicalKeyboardKey.numpadEnter, meta: mac, control: !mac): commit,
      },
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (snap.amend && snap.amendBase?.pushed == true) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(Icons.warning_amber_rounded, size: 13, color: Palette.warn),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  tr('This commit is already pushed — amending rewrites it, so the next push will be rejected.'),
                  style: TextStyle(fontSize: 11, color: warn),
                ),
              ),
            ]),
            const SizedBox(height: 8),
          ],
          if (ongoing != null && ongoing.conflicts.isNotEmpty) ...[
            Text(
              ongoing.conflicts.length == 1
                  ? tr('Resolve 1 conflicted file first.')
                  : tr('Resolve %lld conflicted files first.', [ongoing.conflicts.length]),
              style: const TextStyle(fontSize: 11, color: Palette.remove),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            height: 104,
            child: Stack(children: [
              Positioned.fill(
                child: TextField(
                  controller: model.commitMessage,
                  focusNode: model.composerFocus,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(fontSize: 13, height: 1.4),
                  decoration: InputDecoration(
                    hintText: tr('Commit message'),
                    hintStyle: TextStyle(color: tertiary),
                    filled: true,
                    fillColor: scheme.surfaceContainerLow,
                    isDense: true,
                    contentPadding: const EdgeInsets.fromLTRB(10, 10, 10, 22),
                    border: border(Colors.transparent, 1),
                    enabledBorder: border(Colors.transparent, 1),
                    focusedBorder: border(accent(context), 1.4),
                  ),
                ),
              ),
              Positioned(
                right: 10,
                bottom: 6,
                child: IgnorePointer(
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: model.commitMessage,
                    builder: (context, value, _) {
                      final subject = value.text.split('\n').first.characters.length;
                      return Text(
                        '$subject / $_subjectLimit',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: subject > _subjectLimit ? warn : tertiary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ]),
          ),
          if (!identityOk) ...[
            const SizedBox(height: 8),
            Row(children: [
              Flexible(
                child: Text(tr('Set your identity in Settings to commit.'),
                    style: TextStyle(fontSize: 11, color: warn)),
              ),
              const SizedBox(width: 8),
              _Link(
                label: tr('Settings'),
                size: 11,
                onTap: () => AppScope.read(context).openSettings(SettingsTab.identity),
              ),
            ]),
          ],
          const SizedBox(height: 10),
          Row(children: [
            if (ongoing == null)
              Pressable(
                onTap: () => AppScope.read(context).send(FfiCommand.setAmend(on_: !snap.amend)),
                checked: snap.amend,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  // The same box as the files' (the row's tap toggles it).
                  StageBox(on: snap.amend, help: '', onTap: null),
                  const SizedBox(width: 2),
                  Text(tr('Amend last commit'), style: TextStyle(fontSize: 12, color: secondary(context))),
                  const SizedBox(width: 4),
                ]),
              ),
            // Takes what the amend toggle leaves, its content against the
            // trailing edge whatever its length.
            if (identityOk)
              Expanded(
                child: Align(
                alignment: Alignment.centerRight,
                child: Tooltip(
                  message: '${snap.identity.name} <${snap.identity.email}>',
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Avatar(snap.identity.name, size: 16),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        snap.identity.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: tertiary),
                      ),
                    ),
                  ]),
                ),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(36),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            onPressed: canCommit ? commit : null,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(_commitTitle(snap), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              Opacity(
                opacity: 0.7,
                child: Text(mac ? '⌘↵' : 'Ctrl+↵', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  /// What the button does: amend, conclude (or go on with) the operation in progress, or commit the staged files.
  static String _commitTitle(FfiSnapshot snap) {
    if (snap.amend) return tr('Amend');
    switch (snap.ongoing?.op) {
      case FfiOperation_Merge():
        return tr('Commit merge');
      case FfiOperation_CherryPick():
        return tr('Commit cherry-pick');
      case FfiOperation_Revert():
        return tr('Commit revert');
      case FfiOperation_Rebase(ours: true):
        return tr('Continue rebase');
      case FfiOperation_Rebase() || FfiOperation_Conflicts() || null:
    }
    final branch = snap.repo?.headBranch;
    final files = snap.status.staged.length;
    if (branch != null) {
      return switch (files) {
        0 => tr('Commit to %@', [branch]),
        1 => tr('Commit 1 file to %@', [branch]),
        _ => tr('Commit %lld files to %@', [files, branch]),
      };
    }
    return switch (files) {
      0 => tr('Commit'),
      1 => tr('Commit 1 file'),
      _ => tr('Commit %lld files', [files]),
    };
  }

  static bool _identityComplete(FfiSnapshot snap) =>
      snap.identity.name.trim().isNotEmpty && snap.identity.email.trim().isNotEmpty;

  /// Amends and operations in progress may have nothing staged; an empty message is reported by the core.
  static bool _canCommit(FfiSnapshot snap) {
    final ongoing = snap.ongoing;
    final hasContent = switch (ongoing?.op) {
      null => snap.amend ? snap.amendBase != null : snap.status.staged.isNotEmpty,
      // A rebase started with git goes on with git.
      FfiOperation_Rebase(ours: false) => false,
      _ => ongoing!.conflicts.isEmpty,
    };
    return hasContent && _identityComplete(snap);
  }
}
