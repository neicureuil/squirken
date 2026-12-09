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
