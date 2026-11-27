/// The trailing column of the repo screen: what the graph selection is
/// about — the selected commit, or the changes in progress for the WIP row
/// (`ChangesInspector`). No tabs: it follows the graph, and shows the changes
/// while nothing is selected so it is never empty.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'changes_inspector.dart';
import 'file_row.dart';
import 'file_tree_view.dart';
import 'menus.dart';
import 'motion.dart';
import 'pressable.dart';

class InspectorView extends StatelessWidget {
  const InspectorView({super.key});

  @override
  Widget build(BuildContext context) {
    final (commit, details) =
        AppScope.select(context, (m) => (m.snap.selection is FfiSelection_Commit, m.snap.commitDetails));
    // Commit ↔ changes cross-fade; moving between commits swaps in place.
    return ViewSwitcher(
      duration: Motion.fast,
      child: KeyedSubtree(
        key: ValueKey(commit ? 'commit' : 'changes'),
        child: _body(context, commit, details),
      ),
    );
  }

  Widget _body(BuildContext context, bool commit, FfiCommitDetails? details) {
    if (!commit) return const ChangesInspector();
    if (details != null) return CommitDetailsView(details: details);
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(height: 8),
        Text(tr('Loading commit…'), style: TextStyle(color: secondary(context))),
      ]),
    );
  }
}

/// A commit: message, one line for who / when / SHA, its actions behind "…",
/// then its changed files (a click pushes the file's diff into the center
/// column). Parents and committer only show when they say something (a
/// merge, someone else committed).
class CommitDetailsView extends StatelessWidget {
  const CommitDetailsView({super.key, required this.details});
  final FfiCommitDetails details;

  @override
  Widget build(BuildContext context) {
    final dim = secondary(context);
    final faint = faintText(context);
    final additions = details.files.fold<int>(0, (n, f) => n + f.additions);
    final deletions = details.files.fold<int>(0, (n, f) => n + f.deletions);
    final digits = const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final caption = TextStyle(fontSize: 12, color: faint);

    // The header scrolls away with the files; the files are a lazy sliver.
    final model = AppScope.read(context);
    final header = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 10, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: SelectableText(details.summary,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: -0.2)),
          ),
          const SizedBox(width: 6),
          Builder(
            builder: (context) => _IconLink(
              icon: Icons.more_horiz,
              size: 18,
              tooltip: tr('More'),
              onTap: () {
                final box = context.findRenderObject()! as RenderBox;
                final at = box.localToGlobal(Offset(0, box.size.height));
                showContextMenu(context, at, commitActionEntries(AppScope.read(context), details.oid));
              },
            ),
          ),
        ]),
      ),
      // Who and when.
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
        child: Row(children: [
          Avatar(details.authorName, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Tooltip(
                message: details.authorEmail,
                child: Text(details.authorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 1),
              Text('${Fmt.relative(details.authorTime)} · ${Fmt.absolute(details.authorTime)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: caption.copyWith(fontSize: 11.5)),
            ]),
          ),
        ]),
      ),
      // The SHA (a click copies it) and the parents (a click reveals one).
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          MetaChip(
            icon: Icons.tag,
            text: details.shortOid,
            tooltip: tr('Copy SHA'),
            onTap: () => model.copy(details.oid),
          ),
          for (final parent in details.parents)
            MetaChip(
              icon: Icons.subdirectory_arrow_right,
              text: parent.length > 7 ? parent.substring(0, 7) : parent,
              tooltip: tr('Parents'),
              onTap: () => model.reveal(parent),
            ),
        ]),
      ),
      if (details.committerName != details.authorName)
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: Text(
            tr('Committer %@, %@', [details.committerName, Fmt.relative(details.committerTime)]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: caption,
          ),
        ),
      if (details.body.isNotEmpty)
        Container(
          margin: const EdgeInsets.fromLTRB(18, 14, 18, 0),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(8),
          ),
          child: _CommitBody(
            key: ValueKey(details.oid),
            text: reflow(details.body),
            style: TextStyle(fontSize: 12.5, color: dim, height: 1.5),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 12, 0),
        child: Row(children: [
          Text(
            details.files.length == 1 ? tr('1 file') : tr('%lld files', [details.files.length]),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          Text('+$additions', style: digits.copyWith(color: Palette.add, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          Text('−$deletions', style: digits.copyWith(color: Palette.remove, fontWeight: FontWeight.w600)),
          const SizedBox(width: 10),
          const FileListToggle(),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
        child: DiffStat(additions: additions, deletions: deletions),
      ),
    ]);
    final rows = fileListRows<FfiFileChange>(
      context,
      items: details.files,
      pathOf: (f) => f.path,
      listKey: 'commit',
      fileRow: (file, depth, showFolder) => _CommitFileRow(
        key: ValueKey(file.path),
        oid: details.oid,
        file: file,
        depth: depth,
        showFolder: showFolder,
      ),
    );
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: header),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        sliver: FileListView.sliver(rows),
      ),
    ]);
  }
}

/// One of the commit's files: a click pushes its diff.
class _CommitFileRow extends StatelessWidget {
  const _CommitFileRow({
    super.key,
    required this.oid,
    required this.file,
    required this.depth,
    required this.showFolder,
  });
  final String oid;
  final FfiFileChange file;
  final int depth;
  final bool showFolder;

  @override
  Widget build(BuildContext context) {
    final request = FfiDiffRequest.commit(oid: oid, path: file.path);
    final (active, cursor) = AppScope.select(
      context,
      (m) => (m.diffFocus && m.snap.diffRequest == request, m.isFileCursor(request)),
    );
    final digits = const TextStyle(fontSize: 11).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return FileRow(
      path: file.path,
      change: file.change,
      active: active,
      cursor: cursor,
      depth: depth,
      showFolder: showFolder,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('+${file.additions}', style: digits.copyWith(color: Palette.add)),
        const SizedBox(width: 4),
        Text('−${file.deletions}', style: digits.copyWith(color: Palette.remove)),
      ]),
      onTap: () => AppScope.read(context).showDiff(request),
    );
  }
}

/// A commit body with its hard wraps undone: the lines of a paragraph are
/// joined so the text follows the panel's width; blank lines, list items,
/// indented (code) lines and trailers keep their line.
String reflow(String body) {
  final out = StringBuffer();
  final keep = RegExp(r'^(\s|[-*•]\s|\d+[.)]\s|[A-Z][\w-]*: )');
  String? prev;
  for (final line in body.split('\n')) {
    final joins = prev != null &&
        prev.trim().isNotEmpty &&
        line.trim().isNotEmpty &&
        !keep.hasMatch(line) &&
        !keep.hasMatch(prev);
    if (prev != null) out.write(joins ? ' ' : '\n');
    out.write(line);
    prev = line;
  }
  return out.toString();
}

/// A commit message body, capped at [_maxLines] lines with a "Show more" /
/// "Show less" link when it runs longer. Keyed by the commit so moving to
/// another commit starts collapsed again.
class _CommitBody extends StatefulWidget {
  const _CommitBody({super.key, required this.text, required this.style});
  final String text;
  final TextStyle style;

  @override
  State<_CommitBody> createState() => _CommitBodyState();
}

class _CommitBodyState extends State<_CommitBody> {
  static const _maxLines = 4;
  bool _expanded = false;

  /// Whether the text runs past `_maxLines`, for the inputs it was measured
  /// with (text, width, style, scale): measured again only when one moves.
  (String, double, TextStyle, TextScaler, TextDirection)? _measuredFor;
  bool _overflows = false;

  bool _overflowsAt(BuildContext context, double width) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final key = (widget.text, width, style, scaler, direction);
    if (_measuredFor != key) {
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: _maxLines,
      )..layout(maxWidth: width);
      _overflows = painter.didExceedMaxLines;
      painter.dispose();
      _measuredFor = key;
    }
    return _overflows;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
        final overflows = _overflowsAt(context, constraints.maxWidth);
        final collapsed = overflows && !_expanded;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AnimatedSize(
            duration: Motion.of(context, Motion.fast),
            curve: Motion.enter,
            alignment: Alignment.topCenter,
            child: collapsed
                // Fades the last lines out so the cut reads as "there's more".
                ? ShaderMask(
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black, Colors.black, Colors.transparent],
                      stops: [0, 0.7, 1],
                    ).createShader(rect),
                    blendMode: BlendMode.dstIn,
                    child: SelectableText(widget.text, style: widget.style, maxLines: _maxLines),
                  )
                : SelectableText(widget.text, style: widget.style),
          ),
          if (overflows) ...[
            const SizedBox(height: 4),
            _TextLink(
              text: _expanded ? tr('Show less') : tr('Show more'),
              style: TextStyle(fontSize: 12, color: accent(context)),
              onTap: () => setState(() => _expanded = !_expanded),
            ),
          ],
        ]);
      });
}

/// A link-styled piece of text (`.buttonStyle(.link)`).
class _TextLink extends StatelessWidget {
  const _TextLink({required this.text, required this.onTap, this.style});
  final String text;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        radius: 3,
        behavior: HitTestBehavior.deferToChild,
        child: Text(text, style: style ?? TextStyle(color: accent(context))),
      );
}

/// A borderless icon button.
class _IconLink extends StatelessWidget {
  const _IconLink({required this.icon, required this.tooltip, required this.onTap, this.size = 12});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Icon(icon, size: size, color: faintText(context)),
          ),
        ),
      );
}
