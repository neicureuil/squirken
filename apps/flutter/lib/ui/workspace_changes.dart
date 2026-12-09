/// The overview's "Changes" mode: every repository of the workspace with
/// changes in progress as a column, side by side — its staged and unstaged
/// files, each unfolding into its patch. Read-only: a double-click (or Open)
/// takes the repository to its own changes view to stage and commit.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../core_text.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'diff_pane.dart';
import 'file_row.dart';
import 'menus.dart';
import 'rows.dart';
import 'shell.dart';
import 'sidebar.dart';

/// Columns for the dirty repositories (as wide as the room allows, within
/// bounds; scrolled sideways past that), then a line naming the clean ones.
class WorkspaceChangesView extends StatefulWidget {
  const WorkspaceChangesView({super.key});

  @override
  State<WorkspaceChangesView> createState() => _WorkspaceChangesViewState();
}

class _WorkspaceChangesViewState extends State<WorkspaceChangesView> {
  /// Shared by the horizontal list and its scrollbar.
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static const _minWidth = 360.0;
  static const _maxWidth = 620.0;
  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    // Which columns show, not their content: a repository's changes rebuild its column alone.
    final (dirty, clean, loading, empty) = AppScope.select(context, (m) {
      final all = m.workspaceChanges;
      return (
        [for (final r in all) if (r.files.isNotEmpty || r.error != null) r.path],
        [for (final r in all) if (!r.loading && r.error == null && r.files.isEmpty) r.name],
        all.any((r) => r.loading),
        all.isEmpty,
      );
    });

    if (dirty.isEmpty) {
      return Center(
        child: loading || empty
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.check_circle_outline, size: 40, color: secondary(context)),
                const SizedBox(height: 10),
                Text(tr('Every repository is clean'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(tr('No changes in progress in this workspace.'),
                    style: TextStyle(fontSize: 13, color: secondary(context))),
              ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final fit = (box.maxWidth - _gap * (dirty.length - 1)) / dirty.length;
          final width = fit.clamp(_minWidth, _maxWidth);
          return Scrollbar(
            controller: _scroll,
            child: ListView.separated(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 12),
              itemCount: dirty.length,
              separatorBuilder: (_, _) => const SizedBox(width: _gap),
              itemBuilder: (_, i) => SizedBox(
                width: width,
                child: _RepoColumn(key: ValueKey(dirty[i]), path: dirty[i]),
              ),
            ),
          );
        }),
      ),
      if (clean.isNotEmpty || loading)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            [
              if (clean.isNotEmpty)
                clean.length == 1
                    ? tr('1 clean repository: %@', [clean.first])
                    : tr('%lld clean repositories: %@', [clean.length, clean.join(', ')]),
              if (loading) tr('Checking…'),
            ].join('  ·  '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: tertiary(context)),
          ),
        ),
    ]);
  }
}

/// One repository: header (name, branch, totals, fold all, Open) over its files.
class _RepoColumn extends StatelessWidget {
  const _RepoColumn({super.key, required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final repo = AppScope.select(context, (m) => m.changesOf(path));
    if (repo == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final (open, allExpanded) = AppScope.select(context, (m) => (
          m.isOpen(path),
          repo.files.isNotEmpty && repo.files.every((f) => m.expandedChanges.contains(changedFileKey(path, f))),
        ));
    void openRepo() => model.openThen(repo.path, const FfiCommand.selectWorkingTree());

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: open ? accent(context).withValues(alpha: 0.5) : separator(context)),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: openRepo,
          onSecondaryTapDown: (d) => showContextMenu(context, d.globalPosition, repoMenuEntries(model, repo.path)),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            color: scheme.surfaceContainerLow,
            child: Row(children: [
              Icon(open ? Icons.folder_open : Icons.folder_outlined,
                  size: 17, color: open ? accent(context) : tertiary(context)),
              const SizedBox(width: 9),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(repo.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(Icons.call_split, size: 12, color: tertiary(context)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(repo.headBranch ?? '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: secondary(context))),
                    ),
                    const SizedBox(width: 10),
                    Text(repo.files.length == 1 ? tr('1 file') : tr('%lld files', [repo.files.length]),
                        style: TextStyle(fontSize: 11.5, color: tertiary(context))),
                    const SizedBox(width: 8),
                    LineCounts(additions: repo.additions, deletions: repo.deletions),
                  ]),
                ]),
              ),
              const SizedBox(width: 6),
              if (repo.files.isNotEmpty)
                IconButton(
                  tooltip: allExpanded ? tr('Collapse all') : tr('Expand all'),
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  icon: Icon(allExpanded ? Icons.unfold_less : Icons.unfold_more, color: secondary(context)),
                  onPressed: () => model.expandAllChanges(repo, !allExpanded),
                ),
              ChromeButton(label: tr('Open'), height: 26, fontSize: 12, onPressed: openRepo),
            ]),
          ),
        ),
        Divider(height: 1, thickness: 1, color: separator(context)),
        Expanded(
          child: repo.error != null
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(CoreText.translate(repo.error!), style: const TextStyle(fontSize: 12, color: Palette.remove)),
                )
              : _FileList(repo: repo),
        ),
      ]),
    );
  }
}

/// The column's body, built lazily: section titles, file rows and the rows
/// of every unfolded patch in one flat list. A click folds / unfolds a file,
/// a double-click opens it in its repository.
class _FileList extends StatelessWidget {
  const _FileList({required this.repo});
  final FfiRepoChanges repo;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    // This repository's unfolded files: the other columns' folds don't rebuild it.
    final unfolded = AppScope.select(
        context, (m) => repo.files.map((f) => changedFileKey(repo.path, f)).where(m.expandedChanges.contains).toSet());
    final items = <Widget Function()>[];

    void section(String title, List<FfiChangedFile> files) {
      if (files.isEmpty) return;
      items.add(() => _SectionTitle('$title  ${files.length}'));
      for (final f in files) {
        final expanded = unfolded.contains(changedFileKey(repo.path, f));
        items.add(() => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FileRow(
                path: f.path,
                change: f.change,
                active: expanded,
                leading: Icon(expanded ? Icons.expand_more : Icons.chevron_right, size: 16, color: tertiary(context)),
                trailing: f.binary ? null : LineCounts(additions: f.additions, deletions: f.deletions),
                onTap: () => model.toggleChangedFile(repo.path, f),
                onDoubleTap: () => model.openChangedFile(repo.path, f),
              ),
            ));
        if (!expanded) continue;
        if (f.binary) {
          items.add(() => _Note(tr('Binary file — no text diff')));
        } else if (f.tooLarge) {
          items.add(() => _Note(tr('Too large to preview: open the repository to see it.')));
        } else if (f.hunks.isEmpty) {
          items.add(() => _Note(tr('No content changes')));
        } else {
          items.addAll(hunkItems(f.hunks));
        }
      }
    }

    section(tr('Staged'), repo.files.where((f) => f.staged).toList());
    section(tr('Changes'), repo.files.where((f) => !f.staged).toList());
    return SelectionArea(
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 8),
        itemCount: items.length,
        itemBuilder: (_, i) => items[i](),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => SelectionContainer.disabled(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Text(text.toUpperCase(),
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: tertiary(context))),
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(34, 4, 12, 8),
        child: Text(text, style: TextStyle(fontSize: 12, color: secondary(context))),
      );
}

/// A read-only preview's rows: each hunk's header then its lines, unified.
List<Widget Function()> hunkItems(List<FfiHunk> hunks) => [
      for (final (i, hunk) in hunks.indexed) ...[
        () => HunkHeader(index: i, text: hunk.header, action: null),
        for (final line in hunk.lines)
          () => CodeLine(
                number: line.newLineno,
                text: line.content,
                spans: line.spans,
                kind: line.kind,
                oldNumber: line.oldLineno,
                unified: true,
              ),
      ],
      () => const SizedBox(height: 6),
    ];

/// "+12 −3" in the add / remove colors (zeros left out).
class LineCounts extends StatelessWidget {
  const LineCounts({super.key, required this.additions, required this.deletions});
  final int additions;
  final int deletions;

  @override
  Widget build(BuildContext context) {
    const figures = [FontFeature.tabularFigures()];
    TextStyle style(Color c) => TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: c, fontFeatures: figures);
    return SelectionContainer.disabled(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (additions > 0) Text('+$additions', style: style(Palette.add)),
        if (additions > 0 && deletions > 0) const SizedBox(width: 5),
        if (deletions > 0) Text('−$deletions', style: style(Palette.remove)),
      ]),
    );
  }
}
