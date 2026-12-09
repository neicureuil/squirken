part of '../sheets.dart';

// MARK: - Pull requests

/// The forge's remote's prefix of its branch names ("origin/").
String forgePrefix(AppModel model) => '${model.snap.pulls?.remote}/';

/// The branches of the forge's remote by their name there, the usual default branches first.
List<String> forgeBranches(AppModel model) {
  final prefix = forgePrefix(model);
  final names = [
    for (final b in model.refs.branches)
      if (b.kind == FfiBranchKind.remote && b.name.startsWith(prefix)) b.name.substring(prefix.length),
  ];
  const usual = ['main', 'master', 'develop'];
  int rank(String n) => usual.contains(n) ? usual.indexOf(n) : usual.length;
  return names..sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : a.compareTo(b));
}

/// A label over a dropdown of `options`, styled like a [SheetField]; `labelOf` names an option (else the option itself).
class SheetPicker extends StatelessWidget {
  const SheetPicker({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.labelOf,
  });
  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final String Function(String)? labelOf;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      FieldLabel(label),
      InputDecorator(
        decoration: fieldDecoration(context).copyWith(contentPadding: const EdgeInsets.fromLTRB(12, 4, 8, 4)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: options.contains(value) ? value : null,
            isExpanded: true,
            isDense: true,
            borderRadius: BorderRadius.circular(8),
            dropdownColor: scheme.surface,
            icon: Icon(Icons.unfold_more, size: 16, color: scheme.outline),
            style: TextStyle(fontSize: 13, color: scheme.onSurface),
            onChanged: (v) => v == null ? null : onChanged(v),
            items: [
              for (final o in options)
                DropdownMenuItem(value: o, child: Text(labelOf?.call(o) ?? o, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      ),
    ]);
  }
}

/// Open a pull request: which branch into which, its title and description.
class CreatePullForm extends StatefulWidget {
  const CreatePullForm({super.key, this.source});
  final String? source;

  @override
  State<CreatePullForm> createState() => _CreatePullFormState();
}

class _CreatePullFormState extends State<CreatePullForm> with _Texts {
  late String? _source = widget.source ?? AppScope.read(context).snap.repo?.headBranch;
  String? _target;
  late final _title = text(_titleFor(_source));
  late final _body = text();
  bool _draft = false;

  /// The source tip's commit summary (its local branch, else the forge's), else nothing to start from.
  String _titleFor(String? source) {
    if (source == null) return '';
    final model = AppScope.read(context);
    FfiBranch? find(FfiBranchKind kind, String name) =>
        model.refs.branches.where((b) => b.kind == kind && b.name == name).firstOrNull;
    final tip = (find(FfiBranchKind.local, source) ?? find(FfiBranchKind.remote, '${forgePrefix(model)}$source'))?.target;
    return tip == null ? '' : model.commitSummary(tip) ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final locals = [for (final b in model.refs.branches) if (b.kind == FfiBranchKind.local) b.name];
    final remotes = forgeBranches(model);
    final sources = [...locals, ...remotes.where((r) => !locals.contains(r))];
    final targets = remotes.where((t) => t != _source).toList();
    final target = _target ?? targets.firstOrNull;
    return SheetForm(
      title: tr('Create pull request'),
      icon: Icons.merge_type,
      subtitle: model.snap.pulls?.repo,
      width: 540,
      primary: tr('Create pull request'),
      primaryEnabled: _source != null && target != null && _title.text.trim().isNotEmpty,
      submitWithModifier: true,
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.createPull(
            source: _source!, target: target!, title: _title.text.trim(), body: _body.text, draft: _draft));
      },
      children: [
        SheetPicker(
            label: tr('From'),
            value: _source,
            options: sources,
            labelOf: (b) => locals.contains(b) ? b : '${forgePrefix(model)}$b',
            onChanged: (v) => setState(() {
                  _source = v;
                  if (_title.text.trim().isEmpty) _title.text = _titleFor(v);
                })),
        SheetPicker(label: tr('Into'), value: target, options: targets, onChanged: (v) => setState(() => _target = v)),
        SheetField(controller: _title, label: tr('Title'), autofocus: true),
        SheetField(controller: _body, label: tr('Description'), hint: tr('What changes, and why'), lines: 5),
        CheckRow(
          value: _draft,
          onChanged: (on) => setState(() => _draft = on),
          child: Text(tr('Open as a draft'), style: const TextStyle(fontSize: 13)),
        ),
        if (locals.contains(_source))
          Text(tr('The branch must be pushed: the pull request uses its upstream branch.'),
              style: TextStyle(fontSize: 12, color: secondary(context))),
      ],
    );
  }
}

/// Merge a pull request: merge commit, squash or rebase, and whether its branch goes.
class MergePullForm extends StatefulWidget {
  const MergePullForm({super.key, required this.pull});
  final FfiPullRequest pull;

  @override
  State<MergePullForm> createState() => _MergePullFormState();
}

class _MergePullFormState extends State<MergePullForm> {
  FfiMergeMethod _method = FfiMergeMethod.merge;
  bool _deleteBranch = true;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final pull = widget.pull;
    final conflicted = model.pullDetail?.pull.number == pull.number && model.pullDetail?.mergeable == false;
    return SheetForm(
      title: tr('Merge pull request #%@', [pull.number]),
      icon: Icons.call_merge,
      subtitle: '${pull.source} → ${pull.target}',
      primary: tr('Merge'),
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.mergePull(number: pull.number, method: _method, deleteBranch: _deleteBranch));
      },
      children: [
        SegmentedChoice<FfiMergeMethod>(
          expand: true,
          options: [
            (FfiMergeMethod.merge, tr('Merge commit')),
            (FfiMergeMethod.squash, tr('Squash')),
            (FfiMergeMethod.rebase, tr('Rebase')),
          ],
          selected: _method,
          onChanged: (m) => setState(() => _method = m),
        ),
        CheckRow(
          value: _deleteBranch,
          onChanged: (on) => setState(() => _deleteBranch = on),
          child: Text(tr('Delete %@ after merging', [pull.source]), style: const TextStyle(fontSize: 13)),
        ),
        if (conflicted)
          Text(tr('It conflicts with %@: the forge will likely refuse it.', [pull.target]),
              style: TextStyle(fontSize: 12, color: warnText(context))),
      ],
    );
  }
}

/// Approve, request changes or comment on a pull request.
class ReviewPullForm extends StatefulWidget {
  const ReviewPullForm({super.key, required this.pull});
  final FfiPullRequest pull;

  @override
  State<ReviewPullForm> createState() => _ReviewPullFormState();
}

class _ReviewPullFormState extends State<ReviewPullForm> with _Texts {
  FfiReviewVerdict _verdict = FfiReviewVerdict.approve;
  late final _body = text();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final pull = widget.pull;
    final needsText = _verdict != FfiReviewVerdict.approve;
    return SheetForm(
      title: tr('Review pull request #%@', [pull.number]),
      icon: Icons.rate_review_outlined,
      subtitle: pull.title,
      width: 520,
      primary: tr('Send review'),
      primaryEnabled: !needsText || _body.text.trim().isNotEmpty,
      submitWithModifier: true,
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.reviewPull(number: pull.number, verdict: _verdict, body: _body.text.trim()));
      },
      children: [
        SegmentedChoice<FfiReviewVerdict>(
          expand: true,
          options: [
            (FfiReviewVerdict.approve, tr('Approve')),
            (FfiReviewVerdict.requestChanges, tr('Request changes')),
            (FfiReviewVerdict.comment, tr('Comment')),
          ],
          selected: _verdict,
          onChanged: (v) => setState(() => _verdict = v),
        ),
        SheetField(
          controller: _body,
          hint: needsText ? tr('What should change') : tr('Comment (optional)'),
          autofocus: true,
          lines: 4,
        ),
      ],
    );
  }
}

// MARK: - Actions

/// Run a workflow by hand: which one, on which branch of the remote, with what inputs.
class RunWorkflowForm extends StatefulWidget {
  const RunWorkflowForm({super.key, this.workflow});
  final String? workflow;

  @override
  State<RunWorkflowForm> createState() => _RunWorkflowFormState();
}

class _RunWorkflowFormState extends State<RunWorkflowForm> with _Texts {
  late String? _workflow = widget.workflow;
  String? _reference;

  static const _tagPrefix = 'refs/tags/';

  /// Each input's value by `workflow/input`: the typed ones in controllers, the picked ones as text.
  final Map<String, TextEditingController> _typed = {};
  final Map<String, String> _picked = {};

  TextEditingController _field(String key, FfiWorkflowInput input) => _typed.putIfAbsent(key, () => text(input.default_));

  /// A boolean starts on its default (else false), a choice on its default (else its first option).
  String _initial(FfiWorkflowInput input) => switch (input.kind) {
        FfiInputKind_Boolean() => input.default_ == 'true' ? 'true' : 'false',
        FfiInputKind_Choice(:final options) =>
          options.contains(input.default_) ? input.default_ : options.firstOrNull ?? '',
        _ => input.default_,
      };

  String _value(String workflow, FfiWorkflowInput input) {
    final key = '$workflow/${input.name}';
    return switch (input.kind) {
      FfiInputKind_Boolean() || FfiInputKind_Choice() => _picked[key] ?? _initial(input),
      _ => _field(key, input).text,
    };
  }

  Widget _described(String? hint, Widget child) => hint == null ? child : Tooltip(message: hint, child: child);

  Widget _input(String workflow, FfiWorkflowInput input) {
    final key = '$workflow/${input.name}';
    final label = input.required_ ? '${input.name} *' : input.name;
    final hint = input.description.isEmpty ? null : input.description;
    return switch (input.kind) {
      FfiInputKind_Boolean() => CheckRow(
          value: _value(workflow, input) == 'true',
          onChanged: (on) => setState(() => _picked[key] = '$on'),
          child: Text(hint == null ? input.name : '${input.name} — $hint', style: const TextStyle(fontSize: 13)),
        ),
      FfiInputKind_Choice(:final options) => _described(
          hint,
          SheetPicker(
            label: label,
            value: _value(workflow, input),
            options: options,
            onChanged: (v) => setState(() => _picked[key] = v),
          ),
        ),
      _ => SheetField(controller: _field(key, input), label: label, hint: hint),
    };
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final runnable = model.workflows.where((w) => w.dispatchable).toList();
    final workflow = runnable.where((w) => w.id == _workflow).firstOrNull ?? runnable.firstOrNull;
    final branches = forgeBranches(model);
    final refs = [...branches, for (final t in model.refs.tags) '$_tagPrefix${t.name}'];
    final head = model.snap.repo?.headBranch;
    final reference = refs.contains(_reference) ? _reference : (branches.contains(head) ? head : branches.firstOrNull);
    final inputs = workflow?.inputs ?? const <FfiWorkflowInput>[];
    final missing = inputs.any((i) => i.required_ && _value(workflow!.id, i).trim().isEmpty);
    return SheetForm(
      title: tr('Run workflow'),
      icon: Icons.play_arrow,
      subtitle: model.snap.pulls?.repo,
      width: 500,
      primary: tr('Run workflow'),
      primaryEnabled: workflow != null && reference != null && !missing,
      onPrimary: () {
        model.openSheet(null);
        model.dispatchWorkflow(workflow!.id, reference!, [
          for (final i in inputs) FfiInputValue(name: i.name, value: _value(workflow.id, i)),
        ]);
      },
      children: [
        SheetPicker(
          label: tr('Workflow'),
          value: workflow?.id,
          options: [for (final w in runnable) w.id],
          labelOf: (id) => runnable.firstWhere((w) => w.id == id).name,
          onChanged: (v) => setState(() => _workflow = v),
        ),
        SheetPicker(
          label: tr('Ref'),
          value: reference,
          options: refs,
          labelOf: (r) => r.startsWith(_tagPrefix) ? tr('%@ (tag)', [r.substring(_tagPrefix.length)]) : r,
          onChanged: (v) => setState(() => _reference = v),
        ),
        if (workflow != null)
          for (final input in inputs) _input(workflow.id, input),
        if (runnable.isEmpty)
          Text(tr('No workflow of this repository can be run by hand.'),
              style: TextStyle(fontSize: 12, color: secondary(context))),
      ],
    );
  }
}
