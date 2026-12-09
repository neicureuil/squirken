/// The command palette (⌘K): every
/// command the app offers (`paletteEntries`), fuzzy-filtered as you type
/// (`fuzzyScore`), run with Return or a click. ⌘P narrows it to the repositories of every workspace.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'keys.dart';
import 'pressable.dart';

/// One palette command: its (translated) label, a right-aligned hint (a
/// shortcut or a category) and what it does.
class PaletteEntry {
  const PaletteEntry(this.label, this.hint, this.run);
  final String label;
  final String hint;
  final VoidCallback run;
}

/// Every command the palette offers, before filtering — the iced app's set.
List<PaletteEntry> paletteEntries(AppModel model) {
  if (model.paletteRepositories) return _repositoryEntries(model, named: (name) => name);
  final snap = model.snap;
  final out = <PaletteEntry>[
    PaletteEntry(tr('Go to overview'), _shortcut('1'), () => model.setView(FfiView.overview)),
    PaletteEntry(tr('Go to history'), _shortcut('2'), () => model.setView(FfiView.history)),
    PaletteEntry(tr('Go to changes'), _shortcut('3'), () => model.setView(FfiView.changes)),
    PaletteEntry(tr('Browse files'), _shortcut('4'), () => model.setView(FfiView.files)),
    PaletteEntry(tr('Go to pull requests'), _shortcut('5'), () => model.setView(FfiView.pullRequests)),
    PaletteEntry(tr('Go to actions'), _shortcut('6'), () => model.setView(FfiView.actions)),
    PaletteEntry(tr('Refresh'), _shortcut('R'), model.refresh),
  ];
  final repo = snap.repo;
  // The transports wait for a running one to finish, as their shortcuts do
  // (checked when the entry runs: the palette has closed by then).
  void transfer(FfiCommand command) => startTransfer(model, command);

  if (repo != null) {
    out.addAll([
      PaletteEntry(tr('Sync (pull, then push)'), tr('Remote'), () => transfer(const FfiCommand.sync_())),
      PaletteEntry(tr('Fetch'), shortcutLabel('F', shift: true), () => transfer(const FfiCommand.fetch())),
      PaletteEntry(tr('Pull'), shortcutLabel('↓', shift: true), () => transfer(const FfiCommand.pull())),
      PaletteEntry(tr('Push'), shortcutLabel('↑', shift: true), () => transfer(const FfiCommand.push())),
      PaletteEntry(tr('New branch…'), shortcutLabel('B', shift: true), () => model.openSheet(const NewBranchSheet())),
      PaletteEntry(tr('Find a commit…'), shortcutLabel('F'), model.openFind),
      if (snap.pulls != null)
        PaletteEntry(tr('Create pull request…'), tr('Pull requests'), () => model.openSheet(const CreatePullSheet())),
      if (snap.actions != null)
        PaletteEntry(tr('Run workflow…'), tr('Actions'), () => model.openSheet(const RunWorkflowSheet())),
      PaletteEntry(tr('Write a commit message'), shortcutLabel('C', shift: true), model.focusComposer),
    ]);
    if (model.status.staged.isNotEmpty || model.status.unstaged.isNotEmpty) {
      out.add(PaletteEntry(
          tr('Stash changes…'), shortcutLabel('S', shift: true), () => model.openSheet(const NewStashSheet())));
    }
    if (snap.refFilter.hidden.isNotEmpty || snap.refFilter.solo.isNotEmpty) {
      out.add(PaletteEntry(
          tr('Show all branches in graph'), tr('Graph'), () => model.send(const FfiCommand.clearRefFilter())));
    }
    for (final s in model.refs.stashes) {
      out.add(PaletteEntry(tr('Pop stash@{%u}: %@', [s.index, s.message]), tr('Stash'),
          () => model.send(FfiCommand.applyStash(index: s.index, oid: s.oid, pop: true))));
    }
    for (final b in model.refs.branches) {
      if (b.kind != FfiBranchKind.local || b.isHead) continue;
      out.add(PaletteEntry(
          tr('Checkout %@', [b.name]), tr('Branch'), () => model.send(FfiCommand.switchBranch(name: b.name))));
    }
  }
  out.addAll(_repositoryEntries(model, named: (name) => tr('Open %@', [name])));
  for (var i = 0; i < snap.workspaces.length; i++) {
    if (i == snap.activeWorkspace) continue;
    out.add(PaletteEntry(tr('Switch to workspace %@', [snap.workspaces[i].name]),
        i < 9 ? shortcutLabel('${i + 1}', alt: true) : tr('Workspace'), () => model.enterWorkspace(i)));
  }
  out.addAll([
    PaletteEntry(tr('Fetch all repositories'), tr('Workspace'), () => model.send(const FfiCommand.fetchAll())),
    PaletteEntry(tr('Add repository…'), tr('Workspace'), model.pickRepository),
    PaletteEntry(tr('Scan folder for repositories…'), tr('Workspace'), model.scanFolder),
    PaletteEntry(tr('Clone repository…'), tr('Workspace'), () => model.openSheet(const CloneSheet())),
    PaletteEntry(tr('New workspace…'), tr('Workspace'), () => model.openSheet(const NewWorkspaceSheet())),
    PaletteEntry(tr('Toggle light / dark theme'), tr('Appearance'), () {
      model.prefs.theme = model.prefs.theme == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    }),
    PaletteEntry(tr('Settings'), tr('App'), () => model.openSettings(SettingsTab.general)),
    PaletteEntry(tr('Check for updates'), tr('App'), () {
      model.openSettings(SettingsTab.general);
      model.send(const FfiCommand.checkForUpdates(interactive: true));
    }),
  ]);
  return out;
}

/// The repositories of every workspace but the open one, the active workspace's first; the others enter their workspace.
List<PaletteEntry> _repositoryEntries(AppModel model, {required String Function(String name) named}) {
  final snap = model.snap;
  final active = snap.activeWorkspace;
  final order = [if (active < snap.workspaces.length) active, for (var i = 0; i < snap.workspaces.length; i++) if (i != active) i];
  return [
    for (final i in order)
      for (final path in snap.workspaces[i].repos)
        if (!model.isOpen(path))
          i == active
              ? PaletteEntry(named(_lastComponent(path)), tr('Repository'), () => model.open(path))
              : PaletteEntry(named(_lastComponent(path)), snap.workspaces[i].name,
                  () => model.enterWorkspace(i, repo: path)),
  ];
}

String _lastComponent(String path) {
  final trimmed = path.endsWith('/') ? path.substring(0, path.length - 1) : path;
  final cut = trimmed.lastIndexOf(RegExp(r'[/\\]'));
  return cut < 0 ? trimmed : trimmed.substring(cut + 1);
}

/// Entries matching `query`, best first (ties keep the entries' order).
List<PaletteEntry> paletteMatches(AppModel model, String query) {
  final q = query.trim().toLowerCase();
  final scored = <(int, int, PaletteEntry)>[];
  final entries = paletteEntries(model);
  for (var i = 0; i < entries.length; i++) {
    final score = fuzzyScore(q, entries[i].label.toLowerCase());
    if (score != null) scored.add((score, i, entries[i]));
  }
  scored.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final s in scored) s.$3];
}

/// Lower is better, `null` = no match: a substring hit beats a scattered
/// subsequence; earlier hits rank higher (same scoring as the iced app).
int? fuzzyScore(String query, String candidate) {
  if (query.isEmpty) return 0;
  final direct = candidate.indexOf(query);
  if (direct >= 0) return direct;
  var index = 0;
  int? first;
  var last = 0;
  for (final q in query.runes) {
    final ch = String.fromCharCode(q);
    final found = candidate.indexOf(ch, index);
    if (found < 0) return null;
    first ??= found;
    last = found;
    index = found + ch.length;
  }
  return 1000 + (last - (first ?? 0));
}

/// The palette overlay: a dimmed backdrop (click closes) and a search field
/// over the matching commands. ↑ / ↓ move, Return runs, Esc closes.
class CommandPaletteView extends StatefulWidget {
  const CommandPaletteView({super.key, required this.animation});

  /// 0 → 1 as the palette opens, back as it closes (a `Presence`).
  final Animation<double> animation;

  @override
  State<CommandPaletteView> createState() => _CommandPaletteViewState();
}

class _CommandPaletteViewState extends State<CommandPaletteView> {
  static const _rowHeight = 34.0;
  static const _maxHeight = 340.0;

  final _query = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() => _selected = 0));
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _close() => AppScope.read(context).togglePalette(false);

  void _move(int delta, int count) {
    if (count == 0) return;
    setState(() => _selected = ((_selected + delta) % count + count) % count);
    // Keep the selected row in view.
    if (!_scroll.hasClients) return;
    final top = 6 + _selected * (_rowHeight + 2);
    final view = _scroll.position.viewportDimension;
    final offset = _scroll.offset;
    if (top < offset) {
      _scroll.jumpTo(top);
    } else if (top + _rowHeight > offset + view) {
      _scroll.jumpTo((top + _rowHeight + 6 - view).clamp(0, _scroll.position.maxScrollExtent));
    }
  }

  void _run(List<PaletteEntry> matches) {
    if (_selected < 0 || _selected >= matches.length) return;
    final entry = matches[_selected];
    _close();
    entry.run();
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final matches = paletteMatches(model, _query.text);
    final scheme = Theme.of(context).colorScheme;

    final animation = widget.animation;
    return Stack(children: [
        Positioned.fill(
          child: FadeTransition(
            opacity: animation,
            child: GestureDetector(
              onTap: _close,
              child: ColoredBox(color: scheme.scrim.withValues(alpha: 0.18)),
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 80),
            // The card fades in while growing the last few percent, from
            // its top edge.
            child: FadeTransition(
              opacity: animation,
              child: ScaleTransition(
              alignment: Alignment.topCenter,
              scale: Tween(begin: 0.97, end: 1.0).animate(animation),
              child: Material(
              elevation: 24,
              color: scheme.surfaceContainerHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: separator(context)),
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: 560,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Icon(Icons.search, size: 18, color: secondary(context)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Focus(
                          onKeyEvent: (_, event) {
                            if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
                            final key = event.logicalKey;
                            if (key == LogicalKeyboardKey.arrowDown) {
                              _move(1, matches.length);
                            } else if (key == LogicalKeyboardKey.arrowUp) {
                              _move(-1, matches.length);
                            } else if (key == LogicalKeyboardKey.escape) {
                              _close();
                            } else {
                              return KeyEventResult.ignored;
                            }
                            return KeyEventResult.handled;
                          },
                          child: TextField(
                            controller: _query,
                            focusNode: _focus,
                            style: const TextStyle(fontSize: 17),
                            decoration: InputDecoration.collapsed(
                                hintText: model.paletteRepositories ? tr('Open a repository…') : tr('Type a command…')),
                            onSubmitted: (_) => _run(matches),
                          ),
                        ),
                      ),
                    ]),
                  ),
                  const Divider(),
                  if (matches.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(tr('No matching commands'), style: TextStyle(color: secondary(context))),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: _maxHeight),
                      child: ListView.builder(
                        controller: _scroll,
                        shrinkWrap: true,
                        padding: const EdgeInsets.all(6),
                        itemCount: matches.length,
                        itemBuilder: (context, i) => _EntryRow(
                          entry: matches[i],
                          selected: i == _selected,
                          height: _rowHeight,
                          onTap: () {
                            setState(() => _selected = i);
                            _run(matches);
                          },
                        ),
                      ),
                    ),
                ]),
              ),
            ),
              ),
            ),
          ),
        ),
      ]);
  }
}

/// A palette row: label, then the hint right-aligned; lit under the
/// pointer, highlighted when the keys are on it.
class _EntryRow extends StatefulWidget {
  const _EntryRow({required this.entry, required this.selected, required this.height, required this.onTap});
  final PaletteEntry entry;
  final bool selected;
  final double height;
  final VoidCallback onTap;

  @override
  State<_EntryRow> createState() => _EntryRowState();
}

class _EntryRowState extends State<_EntryRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final selected = widget.selected;
    return Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Pressable(
            onTap: widget.onTap,
            selected: selected,
            child: AnimatedContainer(
              duration: Motion.hover(context, selected || _hovered),
              height: widget.height,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: selected
                    ? selectionColor(context)
                    : _hovered
                        ? hoverColor(context)
                        : null,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(children: [
                Expanded(
                  child: Text(entry.label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
                ),
                const SizedBox(width: 8),
                Text(entry.hint, style: TextStyle(fontSize: 11, color: secondary(context))),
              ]),
            ),
          ),
        ),
      );
  }
}

String _shortcut(String key) => shortcutLabel(key);
