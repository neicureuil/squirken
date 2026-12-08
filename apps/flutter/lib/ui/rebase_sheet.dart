/// The interactive rebase editor over the core's plan: reorder, pick an action per commit, reword
/// subjects inline, then run or cancel.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'sheets.dart';

class RebaseEditor extends StatefulWidget {
  const RebaseEditor({super.key});

  @override
  State<RebaseEditor> createState() => _RebaseEditorState();
}

class _RebaseEditorState extends State<RebaseEditor> {
  bool _autostash = true;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (plan, running, dirty) =
        AppScope.select(context, (m) => (m.snap.rebase, m.snap.rebaseRunning, m.changeCount > 0));
    if (plan == null) return const SizedBox.shrink();
    final n = plan.steps.length;
    return SheetForm(
      title: tr('Interactive rebase'),
      icon: Icons.swap_vert,
      subtitle: n == 1
          ? tr(
              'Rewrite 1 commit of “%@” on top of %@. Commits apply top to bottom; squash and fixup meld into the commit above.',
              [plan.branch, plan.baseShort],
            )
          : tr(
              'Rewrite %lld commits of “%@” on top of %@. Commits apply top to bottom; squash and fixup meld into the commit above.',
              [n, plan.branch, plan.baseShort],
            ),
      width: 820,
      // Return edits the reworded subjects: the rebase starts on ⌘↩ only.
      submitWithModifier: true,
      primary: running ? tr('Rebasing…') : tr('Start rebase'),
      primaryEnabled: plan.problem == null && !running,
      onPrimary: () => model.send(FfiCommand.runRebase(autostash: dirty && _autostash)),
      onCancel: () => model.send(const FfiCommand.cancelRebase()),
      children: [
        if (plan.flattenedMerges > 0)
          Text(
            plan.flattenedMerges == 1
                ? tr('1 merge commit in range will be flattened: the merged commits are replayed in line and the merges themselves left out, like `git rebase -i`.')
                : tr('%u merge commits in range will be flattened: the merged commits are replayed in line and the merges themselves left out, like `git rebase -i`.',
                    [plan.flattenedMerges]),
            style: const TextStyle(fontSize: 11.5, color: Palette.modify),
          ),
        if (plan.alreadyUpstream > 0)
          Text(
            plan.alreadyUpstream == 1
                ? tr('1 commit is left out: its change is already in the base.')
                : tr('%u commits are left out: their changes are already in the base.', [plan.alreadyUpstream]),
            style: TextStyle(fontSize: 11.5, color: secondary(context)),
          ),
        SizedBox(
          height: (n * 38.0 + 10).clamp(0, 380),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: separator(context)),
              borderRadius: BorderRadius.circular(6),
            ),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 5),
              itemExtent: 38,
              itemCount: n,
              itemBuilder: (context, i) => _RebaseRow(
                key: ValueKey(plan.steps[i].oid),
                index: i,
                count: n,
                step: plan.steps[i],
                running: running,
              ),
            ),
          ),
        ),
        Text(
          plan.problem ??
              (n == 1
                  ? tr('1 commit → %lld on top of %@', [plan.resultingCommits, plan.baseShort])
                  : tr('%lld commits → %lld on top of %@', [n, plan.resultingCommits, plan.baseShort])),
          style: TextStyle(fontSize: 11.5, color: plan.problem == null ? secondary(context) : Palette.remove),
        ),
        if (dirty)
          CheckRow(
            value: _autostash,
            onChanged: running ? (_) {} : (on) => setState(() => _autostash = on),
            child: Text(tr('Stash local changes during the rebase, then restore them'), style: const TextStyle(fontSize: 13)),
          ),
      ],
    );
  }
}

enum _Kind {
  pick,
  reword,
  squash,
  fixup,
  drop;

  String get label => switch (this) {
        pick => tr('Pick'),
        reword => tr('Reword'),
        squash => tr('Squash'),
        fixup => tr('Fixup'),
        drop => tr('Drop'),
      };
}

class _RebaseRow extends StatefulWidget {
  const _RebaseRow({super.key, required this.index, required this.count, required this.step, required this.running});
  final int index;
  final int count;
  final FfiRebaseStep step;
  final bool running;

  @override
  State<_RebaseRow> createState() => _RebaseRowState();
}

class _RebaseRowState extends State<_RebaseRow> {
  final _subject = TextEditingController();
  final _subjectFocus = FocusNode(debugLabel: 'reword');

  @override
  void initState() {
    super.initState();
    _syncSubject();
  }

  @override
  void didUpdateWidget(_RebaseRow old) {
    super.didUpdateWidget(old);
    _syncSubject();
  }

  /// Follow the core's subject without stomping on what's being typed (the
  /// caret would jump): not while the field has the focus.
  void _syncSubject() {
    if (_subjectFocus.hasFocus) return;
    if (widget.step.action case FfiRebaseAction_Reword(:final subject)) {
      if (_subject.text != subject) _subject.text = subject;
    }
  }

  @override
  void dispose() {
    _subjectFocus.dispose();
    _subject.dispose();
    super.dispose();
  }

  _Kind get _kind => switch (widget.step.action) {
        FfiRebaseAction_Pick() => _Kind.pick,
        FfiRebaseAction_Reword() => _Kind.reword,
        FfiRebaseAction_Squash() => _Kind.squash,
        FfiRebaseAction_Fixup() => _Kind.fixup,
        FfiRebaseAction_Drop() => _Kind.drop,
      };

  void _set(_Kind kind) {
    final action = switch (kind) {
      _Kind.reword => FfiRebaseAction.reword(subject: widget.step.summary),
      _Kind.squash => const FfiRebaseAction.squash(),
      _Kind.fixup => const FfiRebaseAction.fixup(),
      _Kind.drop => const FfiRebaseAction.drop(),
      _Kind.pick => const FfiRebaseAction.pick(),
    };
    AppScope.read(context).send(FfiCommand.rebaseSetAction(index: widget.index, action: action));
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final step = widget.step;
    final running = widget.running;
    final kind = _kind;
    // Squash / fixup rows are indented under the commit they meld into.
    final melds = kind == _Kind.squash || kind == _Kind.fixup;
    final dropped = kind == _Kind.drop;
    final dim = secondary(context);
    Widget arrow(IconData icon, bool enabled, int delta) => InkWell(
          onTap: enabled ? () => model.send(FfiCommand.rebaseMove(index: widget.index, delta: delta)) : null,
          child: Icon(icon, size: 14, color: enabled ? dim : dim.withValues(alpha: 0.3)),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(children: [
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          arrow(Icons.keyboard_arrow_up, widget.index > 0 && !running, -1),
          arrow(Icons.keyboard_arrow_down, widget.index + 1 < widget.count && !running, 1),
        ]),
        const SizedBox(width: 8),
        Text(step.shortOid, style: mono(context, size: 11, color: dim)),
        const SizedBox(width: 8),
        SizedBox(width: melds ? 18 : 0),
        Expanded(
          child: kind == _Kind.reword
              ? TextField(
                  controller: _subject,
                  focusNode: _subjectFocus,
                  style: const TextStyle(fontSize: 13),
                  onChanged: (v) => model.send(
                      FfiCommand.rebaseSetAction(index: widget.index, action: FfiRebaseAction.reword(subject: v))),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: step.summary,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  ),
                )
              : Text(
                  step.summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    decoration: dropped ? TextDecoration.lineThrough : null,
                    color: dropped ? dim.withValues(alpha: 0.6) : null,
                  ),
                ),
        ),
        const SizedBox(width: 8),
        SegmentedButton<_Kind>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity(horizontal: -4, vertical: -4),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12)),
          ),
          segments: [
            for (final k in _Kind.values) ButtonSegment(value: k, label: Text(k.label, maxLines: 1)),
          ],
          selected: {kind},
          onSelectionChanged: running ? null : (s) => _set(s.first),
        ),
      ]),
    );
  }
}
