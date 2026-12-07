/// The pull requests view (⌘5): the repository's pull requests on its forge, and the one picked in detail.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'diff_pane.dart';
import 'file_row.dart';
import 'form_kit.dart';
import 'graph/graph_layout.dart';
import 'markdown_view.dart';
import 'pressable.dart';
import 'shell.dart';
import 'workspace_changes.dart';

/// The list beside the pull request shown; without a connected account, how to get one.
class PullsView extends StatelessWidget {
  const PullsView({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final linked = AppScope.select(context, (m) => m.snap.pulls != null);
    if (!linked) return const _NotLinked();
    final prefs = model.prefs;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Resizable(
        width: prefs.pullsListWidth,
        min: 260,
        max: 560,
        dividerAfter: true,
        onEnd: (w) => prefs
          ..pullsListWidth = w
          ..saveWidths(),
        child: const _PullList(),
      ),
      const Expanded(child: _PullDetailPane()),
    ]);
  }
}

class _NotLinked extends StatelessWidget {
  const _NotLinked();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Unavailable(
          icon: Icons.merge_type,
          title: tr('No pull requests to show'),
          detail: tr(
              "This repository's remote is on no connected account. Connect its GitHub, Gitea or Azure DevOps account."),
        ),
        ModalButton.primary(tr('Open Integrations'), onPressed: () => model.openSettings(SettingsTab.integrations)),
      ]),
    );
  }
}

/// Open / Closed, then the pull requests, most recently updated first.
class _PullList extends StatelessWidget {
  const _PullList();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (pulls, closed, loading, selected) = AppScope.select(
      context,
      (m) => (m.shownPulls, m.pullsClosed, m.snap.pulls?.loading ?? false, m.snap.pulls?.selected),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HeaderBar(children: [
        Segmented<bool>(
          value: closed,
          options: [(false, tr('Active')), (true, tr('Closed'))],
          onChanged: model.showClosedPulls,
        ),
        const Spacer(),
        ChromeButton(
          label: tr('Refresh'),
          icon: Icons.refresh,
          showLabel: false,
          quiet: true,
          tooltip: tr('Refresh'),
          onPressed: loading ? null : () => model.send(FfiCommand.refreshPulls(closed: closed)),
        ),
        ChromeButton(
          label: tr('New'),
          icon: Icons.add,
          showLabel: false,
          quiet: true,
          tooltip: tr('Create pull request…'),
          onPressed: () => model.openSheet(const CreatePullSheet()),
        ),
      ]),
      const Divider(height: 1),
      if (loading) const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: pulls.isEmpty
            ? Unavailable(
                icon: Icons.merge_type,
                title: loading
                    ? tr('Loading…')
                    : closed
                        ? tr('No closed pull requests')
                        : tr('No open pull requests'),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(6),
                itemCount: pulls.length,
                itemBuilder: (_, i) => _PullRow(
                  key: ValueKey('pull:${pulls[i].number}'),
                  pull: pulls[i],
                  selected: pulls[i].number == selected,
                ),
              ),
      ),
    ]);
  }
}

class _PullRow extends StatelessWidget {
  const _PullRow({super.key, required this.pull, required this.selected});
  final FfiPullRequest pull;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final caption = TextStyle(fontSize: 11.5, color: faintText(context));
    return Material(
      color: selected ? selectionColor(context) : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => model.selectPull(pull.number),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _PullStateIcon(pull.state),
              const SizedBox(width: 7),
              Expanded(
                child: Text(pull.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.3)),
              ),
            ]),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 22),
              child: Text(
                '#${pull.number} · ${pull.author} · ${Fmt.relative(pull.updated)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: caption,
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(left: 22),
              child: Text('${pull.source} → ${pull.target}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: monoStyle(context, size: 11, color: secondary(context))),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A pull request's state as a colored icon.
class _PullStateIcon extends StatelessWidget {
  const _PullStateIcon(this.state, {this.size = 15});
  final FfiPullState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (state) {
      FfiPullState.open => (Icons.merge_type, Palette.add, tr('Open pull request')),
      FfiPullState.draft => (Icons.edit_note, faintText(context), tr('Draft pull request')),
      FfiPullState.merged => (Icons.call_merge, Palette.rename, tr('Merged pull request')),
      FfiPullState.closed => (Icons.block, Palette.remove, tr('Closed pull request')),
    };
    return Tooltip(message: label, child: Icon(icon, size: size, color: color));
  }
}

/// The pull request picked, or a hint to pick one.
class _PullDetailPane extends StatelessWidget {
  const _PullDetailPane();

  @override
  Widget build(BuildContext context) {
    final (selected, detail) = AppScope.select(context, (m) => (m.snap.pulls?.selected, m.pullDetail));
    if (selected == null) {
      return Unavailable(icon: Icons.merge_type, title: tr('Select a pull request to see it'));
    }
    if (detail == null || detail.pull.number != selected) return const Center(child: CircularProgressIndicator());
    return _PullDetailView(key: ValueKey('pull-detail:$selected'), detail: detail);
  }
}

/// The detail's tabs.
enum _PullTab { conversation, commits, files, checks }

/// The header and actions, then the conversation, the commits or the files.
class _PullDetailView extends StatefulWidget {
  const _PullDetailView({super.key, required this.detail});
  final FfiPullDetail detail;

  @override
  State<_PullDetailView> createState() => _PullDetailViewState();
}

class _PullDetailViewState extends State<_PullDetailView> {
  final _comment = TextEditingController();
  final Set<String> _expanded = {};
  var _tab = _PullTab.conversation;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final acting = AppScope.select(context, (m) => m.snap.pulls?.acting ?? false);
    final d = widget.detail;
    final items = <Widget Function()>[
      () => _Header(detail: d, acting: acting),
      () => SelectionContainer.disabled(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Segmented<_PullTab>(
                  value: _tab,
                  options: [
                    (_PullTab.conversation, '${tr('Conversation')}  ${d.comments.length}'),
                    (_PullTab.commits, '${tr('Commits')}  ${d.commits.length}'),
                    (_PullTab.files, '${tr('Files')}  ${d.files.length}'),
                    (_PullTab.checks, '${tr('Checks')}  ${d.checks.length}'),
                  ],
                  onChanged: (tab) => setState(() => _tab = tab),
                ),
              ),
            ),
          ),
      () => const Divider(height: 1),
      ...switch (_tab) {
        _PullTab.conversation => [
            if (d.body.trim().isNotEmpty) () => _Body(text: d.body),
            if (d.reviews.isNotEmpty) ...[
              () => _Title(tr('Reviews'), d.reviews.length),
              for (final r in d.reviews) () => _ReviewRow(review: r),
            ],
            if (d.comments.isNotEmpty) () => const SizedBox(height: 10),
            for (final c in d.comments) () => _CommentRow(comment: c),
            () => _CommentBox(
                  controller: _comment,
                  enabled: !acting,
                  onSend: () {
                    model.send(FfiCommand.commentPull(number: d.pull.number, body: _comment.text.trim()));
                    _comment.clear();
                  },
                ),
          ],
        _PullTab.commits => [() => const SizedBox(height: 8), for (final c in d.commits) () => _CommitRow(commit: c)],
        _PullTab.files => [() => const SizedBox(height: 8), ..._fileItems(d)],
        _PullTab.checks => [
            () => const SizedBox(height: 8),
            if (d.checks.isEmpty) () => _Note(tr('No checks on this pull request')),
            for (final c in d.checks) () => _CheckRow(check: c),
          ],
      },
      () => const SizedBox(height: 24),
    ];
    return SelectionArea(
      child: ListView.builder(itemCount: items.length, itemBuilder: (_, i) => items[i]()),
    );
  }

  /// Each file, and the hunks of the unfolded ones.
  List<Widget Function()> _fileItems(FfiPullDetail d) {
    final out = <Widget Function()>[];
    for (final f in d.files) {
      final expanded = _expanded.contains(f.path);
      out.add(() => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FileRow(
              path: f.path,
              change: null,
              active: expanded,
              leading: Icon(expanded ? Icons.expand_more : Icons.chevron_right, size: 16, color: faintText(context)),
              trailing: LineCounts(additions: f.additions, deletions: f.deletions),
              onTap: () => setState(() => expanded ? _expanded.remove(f.path) : _expanded.add(f.path)),
            ),
          ));
      if (!expanded) continue;
      if (f.hunks.isEmpty) {
        out.add(() => _Note(tr('No preview: open the pull request in the browser to see this file.')));
      } else {
        out.addAll(hunkItems(f.hunks));
      }
    }
    return out;
  }
}

/// Title, state, who, branches, checks, and the actions.
class _Header extends StatelessWidget {
  const _Header({required this.detail, required this.acting});
  final FfiPullDetail detail;
  final bool acting;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final pull = detail.pull;
    final open = pull.state == FfiPullState.open || pull.state == FfiPullState.draft;
    final caption = TextStyle(fontSize: 12, color: faintText(context));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: _PullStateIcon(pull.state, size: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText('${pull.title}  #${pull.number}',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: -0.2)),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Avatar(pull.author, size: 22),
          const SizedBox(width: 8),
          Flexible(
            child: Text(pull.author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 6),
          Text('· ${Fmt.relative(pull.updated)}', style: caption),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          MetaChip(icon: Icons.call_split, text: '${pull.source} → ${pull.target}'),
          if (detail.checkState case final checks?) _ChecksChip(checks),
          if (open && detail.mergeable == false)
            MetaChip(icon: Icons.warning_amber_rounded, text: tr('Conflicts with %@', [pull.target]), mono: false),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (open) ...[
            ModalButton.primary(tr('Merge…'),
                icon: Icons.call_merge, onPressed: acting ? null : () => model.openSheet(MergePullSheet(pull))),
            ModalButton(tr('Review…'),
                icon: Icons.rate_review_outlined,
                onPressed: acting ? null : () => model.openSheet(ReviewPullSheet(pull))),
          ],
          ModalButton(tr('Check out'),
              icon: Icons.download_outlined,
              onPressed: () => model.send(FfiCommand.checkoutPull(number: pull.number))),
          ModalButton(tr('Open in browser'),
              icon: Icons.open_in_new,
              iconOnly: true,
              onPressed: () => model.send(FfiCommand.openPullPage(number: pull.number))),
          if (open)
            ModalButton(tr('Close…'),
                icon: Icons.block,
                iconOnly: true,
                onPressed: acting ? null : () => model.openConfirm(ClosePullConfirm(pull.number))),
        ]),
      ]),
    );
  }
}

class _ChecksChip extends StatelessWidget {
  const _ChecksChip(this.checks);
  final FfiCheckState checks;

  @override
  Widget build(BuildContext context) {
    final text = switch (checks) {
      FfiCheckState.pending => tr('Checks running'),
      FfiCheckState.success || FfiCheckState.skipped => tr('Checks passed'),
      FfiCheckState.failure => tr('Checks failed'),
    };
    return MetaChip(icon: _checkIcon(checks), text: text, mono: false);
  }
}

IconData _checkIcon(FfiCheckState state) => switch (state) {
      FfiCheckState.pending => Icons.schedule,
      FfiCheckState.success => Icons.check_circle_outline,
      FfiCheckState.failure => Icons.error_outline,
      FfiCheckState.skipped => Icons.remove_circle_outline,
    };

/// A CI check: its state, name and description; a click opens its page.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check});
  final FfiPullCheck check;

  @override
  Widget build(BuildContext context) {
    final color = switch (check.state) {
      FfiCheckState.pending => Palette.warn,
      FfiCheckState.success => Palette.add,
      FfiCheckState.failure => Palette.remove,
      FfiCheckState.skipped => faintText(context),
    };
    final url = check.url;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Pressable(
        onTap: url == null ? null : () => _openLink(context, url),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            Icon(_checkIcon(check.state), size: 16, color: color),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Text(check.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(check.description,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: faintText(context))),
            ),
            if (url != null) Icon(Icons.open_in_new, size: 14, color: faintText(context)),
          ]),
        ),
      ),
    );
  }
}

void _openLink(BuildContext context, String url) => AppScope.read(context).send(FfiCommand.openLink(url: url));

class _Body extends StatelessWidget {
  const _Body({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(8),
        ),
        child: MarkdownView(text, color: secondary(context), onLink: (url) => _openLink(context, url)),
      );
}

/// A section title with its count.
class _Title extends StatelessWidget {
  const _Title(this.text, this.count);
  final String text;
  final int count;

  @override
  Widget build(BuildContext context) => SelectionContainer.disabled(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
          child: Text(
            '${text.toUpperCase()}  $count',
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: faintText(context)),
          ),
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(46, 4, 20, 8),
        child: Text(text, style: TextStyle(fontSize: 12, color: secondary(context))),
      );
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.review});
  final FfiPullReview review;

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (review.verdict) {
      FfiReviewVerdict.approve => (Icons.check_circle_outline, Palette.add, tr('Approved')),
      FfiReviewVerdict.requestChanges => (Icons.change_circle_outlined, Palette.remove, tr('Requested changes')),
      FfiReviewVerdict.comment => (Icons.chat_bubble_outline, faintText(context), tr('Commented')),
    };
    return _Entry(
      author: review.author,
      time: review.time,
      heading: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500)),
      ]),
      body: review.body,
    );
  }
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({required this.comment});
  final FfiPullComment comment;

  @override
  Widget build(BuildContext context) {
    final at = switch ((comment.path, comment.line)) {
      (final path?, final line?) => '$path:$line',
      (final path?, null) => path,
      _ => null,
    };
    return _Entry(
      author: comment.author,
      time: comment.time,
      heading: at == null ? null : Text(at, style: monoStyle(context, size: 11, color: secondary(context))),
      body: comment.body,
    );
  }
}

/// Someone's avatar, name and time, then what they said.
class _Entry extends StatelessWidget {
  const _Entry({required this.author, required this.time, required this.body, this.heading});
  final String author;
  final int time;
  final Widget? heading;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Avatar(author, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(author, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                if (time > 0) Text(Fmt.relative(time), style: TextStyle(fontSize: 11.5, color: faintText(context))),
                ?heading,
              ]),
              if (body.trim().isNotEmpty) ...[
                const SizedBox(height: 3),
                MarkdownView(body, onLink: (url) => _openLink(context, url)),
              ],
            ]),
          ),
        ]),
      );
}

class _CommentBox extends StatelessWidget {
  const _CommentBox({required this.controller, required this.enabled, required this.onSend});
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => SelectionContainer.disabled(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            TextField(
              controller: controller,
              minLines: 2,
              maxLines: 8,
              style: const TextStyle(fontSize: 13),
              decoration: fieldDecoration(context, hint: tr('Leave a comment')),
            ),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: controller,
              builder: (_, _) =>
                  ModalButton(tr('Comment'), onPressed: enabled && controller.text.trim().isNotEmpty ? onSend : null),
            ),
          ]),
        ),
      );
}

class _CommitRow extends StatelessWidget {
  const _CommitRow({required this.commit});
  final FfiPullCommit commit;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 3, 20, 3),
        child: Row(children: [
          Text(shortSha(commit.oid), style: monoStyle(context, size: 11.5, color: faintText(context))),
          const SizedBox(width: 10),
          Expanded(
            child: Text(commit.summary,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
          ),
          const SizedBox(width: 10),
          Text(commit.author, style: TextStyle(fontSize: 11.5, color: faintText(context))),
        ]),
      );
}
