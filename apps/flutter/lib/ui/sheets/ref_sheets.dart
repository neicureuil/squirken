part of '../sheets.dart';

// MARK: - Branch, tag, stash and reset forms

class NewBranchForm extends StatefulWidget {
  const NewBranchForm({super.key, this.target});
  final String? target;

  @override
  State<NewBranchForm> createState() => _NewBranchFormState();
}

class _NewBranchFormState extends State<NewBranchForm> with _Texts {
  late final _name = text();
  bool _checkout = true;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final trimmed = _name.text.trim();
    final target = widget.target;
    return SheetForm(
      title: tr('New branch'),
      icon: Icons.call_split,
      subtitle: target != null
          ? tr('From commit %@', [shortSha(target)])
          : tr('From %@', [model.snap.repo?.headBranch ?? 'HEAD']),
      primary: tr('Create branch'),
      primaryEnabled: trimmed.isNotEmpty,
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.createBranch(name: trimmed, target: target, checkout: _checkout));
      },
      children: [
        SheetField(controller: _name, hint: 'feature/my-branch', autofocus: true),
        CheckRow(
          value: _checkout,
          onChanged: (on) => setState(() => _checkout = on),
          child: Text(tr('Checkout after creating'), style: const TextStyle(fontSize: 13)),
        ),
      ],
    );
  }
}

class NewTagForm extends StatefulWidget {
  const NewTagForm({super.key, this.target});
  final String? target;

  @override
  State<NewTagForm> createState() => _NewTagFormState();
}

class _NewTagFormState extends State<NewTagForm> with _Texts {
  late final _name = text();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final trimmed = _name.text.trim();
    final target = widget.target;
    return SheetForm(
      title: tr('New tag'),
      icon: Icons.sell_outlined,
      subtitle: target != null ? tr('On commit %@', [shortSha(target)]) : tr('On HEAD'),
      primary: tr('Create tag'),
      primaryEnabled: trimmed.isNotEmpty,
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.createTag(name: trimmed, rev: target));
      },
      children: [SheetField(controller: _name, hint: 'v1.0.0', autofocus: true)],
    );
  }
}

/// Stash a chosen subset of the changed files.
class NewStashForm extends StatefulWidget {
  const NewStashForm({super.key});

  @override
  State<NewStashForm> createState() => _NewStashFormState();
}

class _NewStashFormState extends State<NewStashForm> with _Texts {
  late final _message = text();
  Set<String>? _picked;

  /// Every changed path once, with its change (the working-tree side wins).
  static List<(String, FfiChangeKind)> _files(FfiStatus status) {
    final out = <String, FfiChangeKind>{};
    for (final e in status.staged) {
      out[e.path] = e.change;
    }
    for (final e in status.unstaged) {
      out[e.path] = e.change;
    }
    final keys = out.keys.toList()..sort();
    return [for (final k in keys) (k, out[k]!)];
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final files = _files(model.status);
    final picked = _picked ??= {for (final f in files) f.$1};
    final chosen = files.where((f) => picked.contains(f.$1)).length;
    return SheetForm(
      title: tr('Stash changes'),
      icon: Icons.archive_outlined,
      subtitle: tr('Shelve the selected changes — staged and unstaged parts alike. The rest stays in the working tree.'),
      width: 520,
      primary: tr('Stash'),
      primaryEnabled: chosen > 0,
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.saveStash(message: _message.text, paths: picked.toList()));
      },
      children: [
        SheetField(controller: _message, hint: tr('Message (optional)'), autofocus: true),
        CheckRow(
          value: chosen == files.length && files.isNotEmpty,
          onChanged: (on) => setState(() => _picked = on ? {for (final f in files) f.$1} : {}),
          child: Text(tr('%lld of %lld files', [chosen, files.length]), style: const TextStyle(fontSize: 13)),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final (path, change) in files)
                CheckRow(
                  value: picked.contains(path),
                  onChanged: (on) => setState(() => on ? picked.add(path) : picked.remove(path)),
                  child: Row(children: [
                    ChangeBadge(change),
                    const SizedBox(width: 6),
                    Expanded(
                      // Truncate the head: the file name matters most.
                      child: Text(path, maxLines: 1, overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl, textAlign: TextAlign.left,
                          style: const TextStyle(fontSize: 13)),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Reset the current branch: soft / mixed / hard.
class ResetForm extends StatelessWidget {
  const ResetForm({super.key, required this.oid});
  final String oid;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final branch = model.snap.repo?.headBranch ?? 'HEAD';
    Widget choice(FfiResetMode mode, String title, String detail, {bool danger = false}) => Material(
          color: secondary(context).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              model.openSheet(null);
              model.send(FfiCommand.resetTo(oid: oid, mode: mode));
            },
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: TextStyle(fontWeight: FontWeight.w500, color: danger ? Palette.remove : null)),
                    const SizedBox(height: 2),
                    Text(detail, style: TextStyle(fontSize: 11.5, color: secondary(context))),
                  ]),
                ),
                Icon(Icons.chevron_right, color: secondary(context).withValues(alpha: 0.5)),
              ]),
            ),
          ),
        );
    return SheetForm(
      title: tr('Reset current branch'),
      icon: Icons.restore,
      subtitle: tr('Move “%@” to %@. The previous tip is kept in ORIG_HEAD.', [branch, shortSha(oid)]),
      children: [
        Column(children: [
          choice(FfiResetMode.soft, tr('Soft'), tr('Keep all changes, staged')),
          const SizedBox(height: 8),
          choice(FfiResetMode.mixed, tr('Mixed'), tr('Keep all changes, unstaged')),
          const SizedBox(height: 8),
          choice(FfiResetMode.hard, tr('Hard'), tr("Discard all changes — can't be undone"), danger: true),
        ]),
      ],
    );
  }
}

/// A new worktree: on an existing branch, or on a new one from a commit (HEAD by default).
class NewWorktreeForm extends StatefulWidget {
  const NewWorktreeForm({super.key, this.branch, this.from});
  final String? branch;
  final String? from;

  @override
  State<NewWorktreeForm> createState() => _NewWorktreeFormState();
}

class _NewWorktreeFormState extends State<NewWorktreeForm> with _Texts {
  late bool _newBranch = widget.branch == null;
  late String? _existing = widget.branch;
  late final _name = text();
  late final _path = text(_suggestion(AppScope.read(context)));
  bool _pathEdited = false;
  bool _open = true;

  /// Local branches not checked out in any worktree.
  List<String> _free(AppModel model) {
    final taken = {for (final w in model.refs.worktrees) w.branch};
    return [
      for (final b in model.refs.branches)
        if (b.kind == FfiBranchKind.local && !taken.contains(b.name)) b.name,
    ];
  }

  String get _branch => _newBranch ? _name.text.trim() : (_existing ?? '');

  /// `<parent of the repo>/<repo>-<branch>`.
  String _suggestion(AppModel model) {
    final repo = model.snap.repo;
    if (repo == null) return '';
    final branch = _branch.replaceAll(RegExp(r'[/\\\s]+'), '-');
    return '${parentPath(repo.path)}${branch.isEmpty ? repo.name : '${repo.name}-$branch'}';
  }

  /// Follow the branch, until the folder is edited by hand.
  void _update(VoidCallback change) {
    setState(change);
    if (!_pathEdited) _path.text = _suggestion(AppScope.read(context));
  }

  Future<void> _choose(AppModel model) async {
    final dir = await model.chooseFolder();
    if (dir == null || !mounted) return;
    _pathEdited = true;
    _path.text = '$dir/${lastPathComponent(_path.text)}';
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final free = _free(model);
    final from = widget.from;
    return SheetForm(
      title: tr('New worktree'),
      icon: Icons.account_tree_outlined,
      subtitle: tr('Check out a branch in its own folder, next to this one.'),
      width: 520,
      primary: tr('Create worktree'),
      primaryEnabled: _branch.isNotEmpty && _path.text.trim().isNotEmpty,
      onPrimary: () {
        model.openSheet(null);
        model.send(
          FfiCommand.createWorktree(
            path: _path.text.trim(),
            branch: _branch,
            newFrom: _newBranch ? (from ?? 'HEAD') : null,
            open: _open,
          ),
        );
      },
      children: [
        if (from == null)
          SegmentedChoice<bool>(
            options: [(false, tr('Existing branch')), (true, tr('New branch'))],
            selected: _newBranch,
            onChanged: (on) => _update(() => _newBranch = on),
            expand: true,
          ),
        if (_newBranch)
          SheetField(
            controller: _name,
            label: from != null
                ? tr('New branch from commit %@', [shortSha(from)])
                : tr('New branch from %@', [model.snap.repo?.headBranch ?? 'HEAD']),
            hint: 'feature/my-branch',
            autofocus: true,
            onChanged: (_) => _update(() {}),
          )
        else if (free.isEmpty)
          Text(tr('Every local branch is already checked out.'), style: TextStyle(color: secondary(context)))
        else
          SheetPicker(
            label: tr('Branch'),
            value: free.contains(_existing) ? _existing : null,
            options: free,
            onChanged: (b) => _update(() => _existing = b),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: SheetField(controller: _path, label: tr('Folder'), onChanged: (_) => _pathEdited = true),
            ),
            const SizedBox(width: 8),
            ModalButton(tr('Choose…'), icon: Icons.folder_open_outlined, onPressed: () => _choose(model)),
          ],
        ),
        CheckRow(
          value: _open,
          onChanged: (on) => setState(() => _open = on),
          child: Text(tr('Open after creating'), style: const TextStyle(fontSize: 13)),
        ),
      ],
    );
  }
}

/// Remove a linked worktree and its folder.
class RemoveWorktreeForm extends StatefulWidget {
  const RemoveWorktreeForm({super.key, required this.worktree});
  final FfiWorktree worktree;

  @override
  State<RemoveWorktreeForm> createState() => _RemoveWorktreeFormState();
}

class _RemoveWorktreeFormState extends State<RemoveWorktreeForm> {
  bool _force = false;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final worktree = widget.worktree;
    return SheetForm(
      title: tr('Remove worktree “%@”?', [lastPathComponent(worktree.path)]),
      icon: Icons.delete_outline,
      subtitle: worktree.path,
      primary: tr('Remove'),
      destructive: true,
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.removeWorktree(name: worktree.name!, force: _force));
      },
      children: [
        Text(
          tr('Its folder is deleted. Its branch and commits stay in the repository.'),
          style: TextStyle(fontSize: 13, height: 1.45, color: secondary(context)),
        ),
        CheckRow(
          value: _force,
          onChanged: (on) => setState(() => _force = on),
          child: Text(tr('Remove even with uncommitted changes (they are lost)'), style: const TextStyle(fontSize: 13)),
        ),
      ],
    );
  }
}
