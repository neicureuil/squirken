/// The file browser (⌘4): a commit's or the working tree's files, and the open one highlighted.
library;

import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'diff_pane.dart';
import 'file_row.dart';
import 'file_tree_view.dart';
import 'graph/graph_layout.dart';
import 'menus.dart';
import 'shell.dart';
import 'sidebar.dart' show repoFilePath, revealInFileManager, revealLabel;

/// The folder tree beside the open file.
class FilesView extends StatelessWidget {
  const FilesView({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = AppScope.read(context).prefs;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Resizable(
        width: prefs.filesTreeWidth,
        min: 240,
        max: 520,
        dividerAfter: true,
        onEnd: (w) => prefs
          ..filesTreeWidth = w
          ..saveWidths(),
        child: const _FileTree(),
      ),
      const Expanded(child: _FileContent()),
    ]);
  }
}

/// The source switch, then the files: folders start folded.
class _FileTree extends StatelessWidget {
  const _FileTree();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (tree, open) = AppScope.select(context, (m) => (m.browserTree, m.snap.files?.openPath));
    final fileIcon = Row(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(width: 17),
      Icon(Icons.insert_drive_file_outlined, size: 15, color: secondary(context)),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _SourceBar(),
      const Divider(height: 1),
      Expanded(
        child: FileListView(
          padding: const EdgeInsets.all(6),
          rows: fileListRows<String>(
            context,
            tree: tree,
            pathOf: (p) => p,
            listKey: AppModel.filesListKey,
            fileRow: (path, depth, _) => FileRow(
              key: ValueKey('file:$path'),
              path: path,
              change: null,
              active: path == open,
              depth: depth,
              showFolder: false,
              leading: fileIcon,
              onTap: () => model.openBrowsedFile(path),
              onSecondaryTapDown: (details) => _showMenu(context, model, path, details.globalPosition),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// A file's menu: reveal it, when it is on disk (a commit's file may not be).
void _showMenu(BuildContext context, AppModel model, String rel, Offset position) {
  final path = repoFilePath(model, rel);
  if (path == null || !File(path).existsSync()) return;
  showContextMenu(context, position, [MenuEntry(revealLabel(), () => revealInFileManager(path))]);
}

/// Working tree / HEAD / the commit browsed, if it isn't HEAD.
class _SourceBar extends StatelessWidget {
  const _SourceBar();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (source, head) = AppScope.select(context, (m) => (m.snap.files?.source, m.snap.repo?.headOid));
    const workingTree = FfiTreeSource.workingTree();
    final headSource = head == null ? null : FfiTreeSource.commit(oid: head);
    return HeaderBar(children: [
      Segmented<FfiTreeSource>(
        value: source ?? workingTree,
        options: [
          (workingTree, tr('Working tree')),
          if (headSource != null) (headSource, 'HEAD'),
          if (source case FfiTreeSource_Commit(:final oid) when source != headSource) (source, shortSha(oid)),
        ],
        onChanged: model.browseFiles,
      ),
    ]);
  }
}

/// The open file's lines, numbered and highlighted; or why there are none.
class _FileContent extends StatelessWidget {
  const _FileContent();

  @override
  Widget build(BuildContext context) {
    final (file, openPath) = AppScope.select(context, (m) => (m.browsedFile, m.snap.files?.openPath));
    if (openPath == null) {
      return Unavailable(icon: Icons.description_outlined, title: tr('Select a file to see its content'));
    }
    if (file == null || file.path != openPath) return const Center(child: CircularProgressIndicator());
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HeaderBar(children: [Expanded(child: PathLabel(file.path))]),
      const Divider(height: 1),
      Expanded(child: _body(file)),
    ]);
  }

  Widget _body(FfiFileView file) => switch (file.content) {
        FfiFileContent_Binary() => Unavailable(icon: Icons.memory_outlined, title: tr('Binary file — not shown')),
        FfiFileContent_TooLarge(:final size) => Unavailable(
            icon: Icons.description_outlined,
            title: tr('File too large to show (%@ MiB)', [(size.toDouble() / (1024 * 1024)).toStringAsFixed(1)]),
          ),
        FfiFileContent_Text(lineCount: 0) => Unavailable(icon: Icons.description_outlined, title: tr('Empty file')),
        FfiFileContent_Text(:final lineCount) => _FileLines(count: lineCount),
      };
}

/// The open file's lines, lazily: the pages of the rows built are fetched after the frame, not from the builder.
class _FileLines extends StatefulWidget {
  const _FileLines({required this.count});
  final int count;

  @override
  State<_FileLines> createState() => _FileLinesState();
}

class _FileLinesState extends State<_FileLines> {
  /// The rows built since the last fetch (`null`: none).
  (int, int)? _built;

  void _noteBuilt(int i) {
    final built = _built;
    if (built == null) WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
    _built = built == null ? (i, i) : (min(built.$1, i), max(built.$2, i));
  }

  void _fetch() {
    final built = _built;
    _built = null;
    if (mounted && built != null) AppScope.read(context).loadBrowsedLines(built.$1, built.$2);
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    AppScope.select(context, (m) => m.filePagesRev);
    return SelectionArea(
      child: ListView.builder(
        itemCount: widget.count,
        itemBuilder: (context, i) {
          _noteBuilt(i);
          final line = model.browsedLine(i);
          return CodeLine(
            number: i + 1,
            text: line?.text ?? '',
            spans: line?.spans ?? const [],
            kind: FfiLineKind.context,
            marker: false,
          );
        },
      ),
    );
  }
}
