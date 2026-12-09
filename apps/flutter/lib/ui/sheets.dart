/// Every form sheet and confirmation: the
/// shared `SheetForm` frame, the branch / tag / stash / reset / workspace /
/// clone / credentials forms, and `ConfirmHost` (one dialog per `Confirm`).
/// Settings and the rebase editor live in `settings.dart` and
/// `rebase_sheet.dart`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../bridge.dart';
import '../core_text.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'form_kit.dart';
import 'graph/graph_layout.dart';
import 'rebase_sheet.dart';
import 'settings.dart';
import 'workspace_look.dart';

/// The sheet the shell shows over its barrier.
class SheetHost extends StatelessWidget {
  const SheetHost({super.key, required this.sheet});
  final Sheet sheet;

  @override
  Widget build(BuildContext context) {
    final key = ObjectKey(sheet);
    return switch (sheet) {
      NewBranchSheet(:final target) => NewBranchForm(key: key, target: target),
      NewTagSheet(:final target) => NewTagForm(key: key, target: target),
      NewStashSheet() => NewStashForm(key: key),
      ResetSheet(:final oid) => ResetForm(key: key, oid: oid),
      NewWorkspaceSheet() => NewWorkspaceForm(key: key),
      WorkspaceSettingsSheet(:final index) => WorkspaceSettingsForm(key: key, index: index),
      CloneSheet() => CloneForm(key: key),
      RebaseSheet() => RebaseEditor(key: key),
      CredentialsSheet(:final target, :final ssh, :final username) =>
        CredentialsForm(key: key, target: target, ssh: ssh, username: username ?? ''),
      CreatePullSheet(:final source) => CreatePullForm(key: key, source: source),
      MergePullSheet(:final pull) => MergePullForm(key: key, pull: pull),
      ReviewPullSheet(:final pull) => ReviewPullForm(key: key, pull: pull),
      RunWorkflowSheet(:final workflow) => RunWorkflowForm(key: key, workflow: workflow),
      SettingsSheet() => SettingsView(key: key),
      UpdateSheet() => UpdateForm(key: key),
    };
  }
}

/// The common sheet frame: a header (icon tile, title, subtitle, ×), the
/// content, and a footer bar with Cancel + the primary button. Return runs
/// the primary action (when enabled) — ⌘↩ / Ctrl+↩ with
/// `submitWithModifier`, for forms whose fields take Return — Escape cancels.
class SheetForm extends StatefulWidget {
  const SheetForm({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.width = 460,
    this.primary,
    this.primaryEnabled = true,
    this.destructive = false,
    this.onPrimary,
    this.onCancel,
    this.cancelLabel,
    this.submitWithModifier = false,
    required this.children,
  });

  final String title;
  final String? subtitle;

  /// Shown in a tinted tile before the title (red when `destructive`).
  final IconData? icon;
  final double width;
  final String? primary;
  final bool primaryEnabled;

  /// The primary action loses something (a red button).
  final bool destructive;
  final VoidCallback? onPrimary;

  /// Runs before the sheet closes on Cancel / Escape.
  final VoidCallback? onCancel;

  /// Replaces "Cancel" on the secondary button.
  final String? cancelLabel;

  /// Return alone doesn't submit (a field uses it); ⌘↩ / Ctrl+↩ does.
  final bool submitWithModifier;
  final List<Widget> children;

  @override
  State<SheetForm> createState() => _SheetFormState();
}

class _SheetFormState extends State<SheetForm> {
  final _focus = FocusNode(debugLabel: 'SheetForm');

  @override
  void initState() {
    super.initState();
    // Take focus so Return / Escape reach this form (a field may take it after).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_focus.hasFocus) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _cancel() {
    final model = AppScope.read(context);
    widget.onCancel?.call();
    model.openSheet(null);
  }

  void _submit() {
    if (widget.primary != null && widget.primaryEnabled) widget.onPrimary?.call();
  }

  @override
  Widget build(BuildContext context) {
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    final modifier = widget.submitWithModifier;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _cancel,
        SingleActivator(LogicalKeyboardKey.enter, meta: modifier && mac, control: modifier && !mac): _submit,
        SingleActivator(LogicalKeyboardKey.numpadEnter, meta: modifier && mac, control: modifier && !mac): _submit,
      },
      child: Focus(
        focusNode: _focus,
        child: SizedBox(
          width: widget.width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ModalHeader(
                title: widget.title,
                subtitle: widget.subtitle,
                icon: widget.icon,
                color: widget.destructive ? Palette.remove : accent(context),
                onClose: _cancel,
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < widget.children.length; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        widget.children[i],
                      ],
                    ],
                  ),
                ),
              ),
              ModalFooter(children: [
                ModalButton(widget.cancelLabel ?? tr('Cancel'), onPressed: _cancel),
                if (widget.primary != null)
                  widget.destructive
                      ? ModalButton.destructive(widget.primary!,
                          onPressed: widget.primaryEnabled ? widget.onPrimary : null)
                      : ModalButton.primary(widget.primary!,
                          onPressed: widget.primaryEnabled ? widget.onPrimary : null),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// A modal's head: icon tile, title, subtitle, close button.
class ModalHeader extends StatelessWidget {
  const ModalHeader({
    super.key,
    required this.title,
    required this.onClose,
    this.subtitle,
    this.icon,
    this.color,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? color;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (icon != null) ...[IconTile(icon!, color: color ?? accent(context)), const SizedBox(width: 12)],
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: icon != null && subtitle == null ? 8 : 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.25)),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle!, style: TextStyle(fontSize: 12.5, height: 1.4, color: secondary(context))),
                ],
              ]),
            ),
          ),
          const SizedBox(width: 8),
          CloseButtonSmall(onPressed: onClose),
        ]),
      );
}

/// A modal's foot: a tinted bar with the buttons on the right (and
/// optionally something on the left).
class ModalFooter extends StatelessWidget {
  const ModalFooter({super.key, required this.children, this.leading});
  final List<Widget> children;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        ?leading,
        const Spacer(),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          children[i],
        ],
      ]),
    );
  }
}

/// A compact text field; `autofocus` takes the focus once shown (plain
/// `autofocus` loses to the window's own focus).
class SheetField extends StatefulWidget {
  const SheetField({
    super.key,
    required this.controller,
    this.hint,
    this.label,
    this.obscure = false,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.icon,
    this.lines = 1,
  });

  final TextEditingController controller;
  final String? hint;

  /// Shown over the field.
  final String? label;

  /// A leading icon inside the field.
  final IconData? icon;
  final bool obscure;
  final bool autofocus;

  /// Lines shown; more than one makes a multiline field growing up to twice that.
  final int lines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<SheetField> createState() => _SheetFieldState();
}

class _SheetFieldState extends State<SheetField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: widget.controller,
      focusNode: _focus,
      obscureText: widget.obscure,
      minLines: widget.lines,
      maxLines: widget.lines == 1 ? 1 : widget.lines * 2,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      style: const TextStyle(fontSize: 13),
      decoration: fieldDecoration(context, hint: widget.hint, icon: widget.icon),
    );
    if (widget.label == null) return field;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      FieldLabel(widget.label!),
      field,
    ]);
  }
}

/// A checkbox with its label; the whole row toggles.
class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.value, required this.onChanged, required this.child});
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(4),
        child: Row(children: [
          Checkbox(
            value: value,
            onChanged: (v) => onChanged(v ?? false),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          const SizedBox(width: 4),
          Expanded(child: child),
        ]),
      );
}

/// Rebuilds when the text of a local controller changes.
mixin _Texts<T extends StatefulWidget> on State<T> {
  TextEditingController text([String initial = '']) {
    final c = TextEditingController(text: initial);
    c.addListener(() {
      if (mounted) setState(() {});
    });
    _owned.add(c);
    return c;
  }

  final List<TextEditingController> _owned = [];

  @override
  void dispose() {
    for (final c in _owned) {
      c.dispose();
    }
    super.dispose();
  }
}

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
    final files = _files(model.snap.status);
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

class NewWorkspaceForm extends StatefulWidget {
  const NewWorkspaceForm({super.key});

  @override
  State<NewWorkspaceForm> createState() => _NewWorkspaceFormState();
}

class _NewWorkspaceFormState extends State<NewWorkspaceForm> with _Texts {
  late final _name = text();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final trimmed = _name.text.trim();
    return SheetForm(
      title: tr('New workspace'),
      icon: Icons.dashboard_customize_outlined,
      subtitle: tr('A named group of repositories you work on together.'),
      primary: tr('Create'),
      primaryEnabled: trimmed.isNotEmpty,
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.createWorkspace(name: trimmed));
      },
      children: [SheetField(controller: _name, hint: tr('Client work'), autofocus: true)],
    );
  }
}

/// Rename workspace `index`, set its identity override and its look, or delete it.
class WorkspaceSettingsForm extends StatefulWidget {
  const WorkspaceSettingsForm({super.key, required this.index});
  final int index;

  @override
  State<WorkspaceSettingsForm> createState() => _WorkspaceSettingsFormState();
}

class _WorkspaceSettingsFormState extends State<WorkspaceSettingsForm> with _Texts {
  late final TextEditingController _name;
  late final TextEditingController _author;
  late final TextEditingController _email;
  late WorkspaceLook _look;

  @override
  void initState() {
    super.initState();
    final ws = AppScope.read(context).snap.workspaces.elementAtOrNull(widget.index);
    _name = text(ws?.name ?? '');
    _author = text(ws?.identity?.name ?? '');
    _email = text(ws?.identity?.email ?? '');
    _look = WorkspaceLook.of(ws);
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final trimmed = FfiIdentity(name: _author.text.trim(), email: _email.text.trim());
    // Identity is all-or-nothing: both fields empty clears the override.
    final cleared = trimmed.name.isEmpty && trimmed.email.isEmpty;
    final complete = trimmed.name.isNotEmpty && trimmed.email.isNotEmpty;
    final valid = _name.text.trim().isNotEmpty && (cleared || complete);
    return SheetForm(
      title: tr('Workspace settings'),
      icon: Icons.tune,
      primary: tr('Save'),
      primaryEnabled: valid,
      onPrimary: () {
        model.openSheet(null);
        model.send(FfiCommand.updateWorkspace(
          index: widget.index,
          name: _name.text,
          identity: cleared ? null : trimmed,
          color: _look.color,
          icon: _look.choice,
        ));
      },
      children: [
        SheetField(controller: _name, label: tr('Name'), autofocus: true),
        FormGroup(
          header: tr('Appearance'),
          children: [
            WorkspaceLookPicker(name: _name.text.trim(), look: _look, onChanged: (look) => setState(() => _look = look)),
          ],
        ),
        FormGroup(
          header: tr('Commit identity override'),
          footer: tr('Used for every repository of this workspace, over git config. Leave both empty to use git config.'),
          children: [
            SheetField(controller: _author, label: tr('Author name')),
            SheetField(controller: _email, label: tr('Author email')),
          ],
        ),
        Row(children: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Palette.remove),
            onPressed: model.snap.workspaces.length <= 1
                ? null
                : () {
                    model.openSheet(null);
                    model.openConfirm(DeleteWorkspaceConfirm(widget.index, _name.text));
                  },
            child: Text(tr('Delete workspace…')),
          ),
          const Spacer(),
        ]),
      ],
    );
  }
}

/// A grouped-form section: optional header, rounded box, optional footer.
class FormGroup extends StatelessWidget {
  const FormGroup({super.key, this.header, this.footer, required this.children});
  final String? header;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (header != null) SectionTitle(header!),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: separator(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  children[i],
                ],
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 6),
              child: Text(footer!, style: TextStyle(fontSize: 11.5, color: secondary(context))),
            ),
        ],
      );
}

/// A newer release: its notes, then install it in place (macOS) or open its page.
class UpdateForm extends StatelessWidget {
  const UpdateForm({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final update = model.snap.update;
    final release = update.release;
    if (release == null) return const SizedBox.shrink();
    final busy = update.state is FfiUpdateState_Downloading || update.state is FfiUpdateState_Installing;
    return SheetForm(
      title: tr('Squirken %@ is available', [release.version]),
      subtitle: tr('You have version %@.', [update.currentVersion]),
      icon: Icons.system_update_alt,
      width: 520,
      cancelLabel: tr('Later'),
      primary: update.canInstall ? tr('Install and relaunch') : tr('Open release page'),
      primaryEnabled: !busy,
      onPrimary: () => model.send(
          update.canInstall ? const FfiCommand.installUpdate() : const FfiCommand.openReleasePage()),
      children: [
        if (release.notes.trim().isNotEmpty)
          SelectableText(release.notes.trim(), style: const TextStyle(fontSize: 12.5, height: 1.45)),
        UpdateProgress(update.state),
      ],
    );
  }
}

/// The update's download bar, or why it failed; nothing otherwise.
class UpdateProgress extends StatelessWidget {
  const UpdateProgress(this.state, {super.key});
  final FfiUpdateState state;

  @override
  Widget build(BuildContext context) {
    final caption = TextStyle(fontSize: 11.5, color: secondary(context));
    Widget bar(double? value, String label) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LinearProgressIndicator(value: value, minHeight: 4, borderRadius: BorderRadius.circular(2)),
          const SizedBox(height: 6),
          Text(label, style: caption),
        ]);
    return switch (state) {
      FfiUpdateState_Downloading(:final fraction) => bar(fraction, tr('Downloading…')),
      FfiUpdateState_Installing() => bar(null, tr('Installing…')),
      FfiUpdateState_Failed(:final message) =>
        Text(CoreText.translate(message), style: caption.copyWith(color: Palette.remove)),
      _ => const SizedBox.shrink(),
    };
  }
}

/// Clone from a URL, or from a connected hosting account.
class CloneForm extends StatefulWidget {
  const CloneForm({super.key});

  @override
  State<CloneForm> createState() => _CloneFormState();
}

class _CloneFormState extends State<CloneForm> with _Texts {
  late final _url = text();

  void _clone(String url) {
    final model = AppScope.read(context);
    model.openSheet(null);
    model.send(FfiCommand.cloneRepo(url: url));
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = _url.text.trim();
    return SheetForm(
      title: tr('Clone a repository'),
      icon: Icons.download_outlined,
      width: 600,
      primary: tr('Clone'),
      primaryEnabled: trimmed.isNotEmpty,
      onPrimary: () => _clone(trimmed),
      children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionLabel(tr('Clone from URL')),
          const SizedBox(height: 4),
          SheetField(
            controller: _url,
            hint: 'https://github.com/user/repo.git  or  git@host:user/repo.git',
            autofocus: true,
          ),
          const SizedBox(height: 4),
          Text(tr('HTTPS or SSH. Clones into your Documents/Squirken folder.'),
              style: TextStyle(fontSize: 11.5, color: secondary(context))),
        ]),
        const Divider(),
        ForgeSection(onClone: _clone),
      ],
    );
  }
}

/// The Clone sheet's hosting block: a hint to connect an account, else an
/// account picker, search and the picked account's repositories.
class ForgeSection extends StatelessWidget {
  const ForgeSection({super.key, required this.onClone});
  final ValueChanged<String> onClone;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final forge = model.cloneForge;
    final dim = TextStyle(color: secondary(context));
    final caption = TextStyle(fontSize: 11.5, color: secondary(context));

    final List<Widget> body;
    if (forge == null) {
      body = [
        Row(children: [
          Expanded(child: Text(tr('Connect an account in Settings to browse repositories.'), style: dim)),
          const SizedBox(width: 12),
          ModalButton(
            tr('Settings'),
            icon: Icons.settings_outlined,
            onPressed: () => model.openSettings(SettingsTab.integrations),
          ),
        ]),
      ];
    } else {
      void search() => model.send(FfiCommand.forgeSearch(account: forge.id, query: model.forgeSearch.text));
      body = [
        if (model.snap.forges.length > 1)
          SheetPicker(
            label: tr('Account'),
            value: forge.id,
            options: [for (final f in model.snap.forges) f.id],
            labelOf: (id) => model.snap.forges.firstWhere((f) => f.id == id).label,
            onChanged: (id) {
              model.cloneAccount = id;
              model.changed();
            },
          ),
        Row(children: [
          Expanded(
            // Return searches here instead of cloning.
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.enter): search,
                const SingleActivator(LogicalKeyboardKey.numpadEnter): search,
              },
              child: SheetField(
                controller: model.forgeSearch,
                hint: tr('Search %@… (blank = your repos)', [forgeHost(forge)]),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ModalButton(tr('Search'), icon: Icons.search, onPressed: search),
        ]),
        if (forge.busy)
          const Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (forge.repos.isEmpty)
          Text(tr('No repositories yet — search or reload.'), style: dim)
        else
          SizedBox(
            height: 170,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: separator(context)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: ListView.separated(
                itemCount: forge.repos.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final repo = forge.repos[i];
                  final url = repo.cloneUrl;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Flexible(
                              child: Text(repo.fullName, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w500)),
                            ),
                            const SizedBox(width: 6),
                            Pill(text: repo.private ? tr('private') : tr('public'), color: secondary(context)),
                            // Azure DevOps has no stars.
                            if (forge.kind != FfiForgeKind.azureDevOps) ...[
                              const SizedBox(width: 6),
                              Text('★ ${repo.stars}', style: caption),
                            ],
                          ]),
                          if (repo.description != null) ...[
                            const SizedBox(height: 2),
                            Text(repo.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: caption),
                          ],
                          const SizedBox(height: 2),
                          Text(tr('default: %@', [repo.defaultBranch]),
                              style: TextStyle(fontSize: 10.5, color: secondary(context).withValues(alpha: 0.6))),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      if (url != null)
                        ModalButton(tr('Clone'), onPressed: () => onClone(url))
                      else
                        Text(tr('No URL'), style: TextStyle(color: secondary(context).withValues(alpha: 0.6))),
                    ]),
                  );
                },
              ),
            ),
          ),
      ];
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SectionLabel(tr('From an account')),
        for (final w in body) ...[const SizedBox(height: 8), w],
      ],
    );
  }
}

/// A provider's name, as the core spells it (a brand, not translated).
String forgeKindLabel(FfiForgeKind kind) => switch (kind) {
      FfiForgeKind.github => 'GitHub',
      FfiForgeKind.gitea => 'Gitea',
      FfiForgeKind.azureDevOps => 'Azure DevOps',
    };

/// The server an account lives on, without the scheme (with the organization
/// for Azure DevOps): `github.com` for GitHub.
String forgeHost(FfiForge forge) {
  final url = forge.url;
  if (url == null) return 'github.com';
  return url.replaceAll('https://', '').replaceAll('http://', '');
}

/// The core's credential question for a paused transport.
class CredentialsForm extends StatefulWidget {
  const CredentialsForm({super.key, required this.target, required this.ssh, required this.username});
  final String target;
  final bool ssh;
  final String username;

  @override
  State<CredentialsForm> createState() => _CredentialsFormState();
}

class _CredentialsFormState extends State<CredentialsForm> with _Texts {
  late final _username = text(widget.username);
  late final _secret = text();
  bool _remember = true;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final ssh = widget.ssh;
    final ready = _secret.text.isNotEmpty && (ssh || _username.text.trim().isNotEmpty);
    return SheetForm(
      title: ssh ? tr('Unlock SSH key') : tr('Sign in'),
      icon: ssh ? Icons.key_outlined : Icons.lock_outline,
      subtitle: ssh
          ? tr('Enter the passphrase for %@.', [widget.target])
          : tr('%@ requires authentication.', [widget.target]),
      width: 420,
      primary: tr('Continue'),
      primaryEnabled: ready,
      onPrimary: () => model.answerCredentials(username: _username.text, secret: _secret.text, remember: _remember),
      onCancel: model.cancelCredentials,
      children: [
        if (!ssh) SheetField(controller: _username, hint: tr('Username'), autofocus: _username.text.isEmpty),
        SheetField(
          controller: _secret,
          hint: ssh ? tr('Passphrase') : tr('Password or token'),
          obscure: true,
          autofocus: ssh || _username.text.isNotEmpty,
        ),
        CheckRow(
          value: _remember,
          onChanged: (v) => setState(() => _remember = v),
          child: Text(tr('Remember in the keychain'), style: const TextStyle(fontSize: 13)),
        ),
      ],
    );
  }
}

// MARK: - Pull requests

/// The forge's remote's prefix of its branch names ("origin/").
String forgePrefix(AppModel model) => '${model.snap.pulls?.remote}/';

/// The branches of the forge's remote by their name there, the usual default branches first.
List<String> forgeBranches(AppModel model) {
  final prefix = forgePrefix(model);
  final names = [
    for (final b in model.snap.branches)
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
        model.snap.branches.where((b) => b.kind == kind && b.name == name).firstOrNull;
    final tip = (find(FfiBranchKind.local, source) ?? find(FfiBranchKind.remote, '${forgePrefix(model)}$source'))?.target;
    return tip == null ? '' : model.commitSummary(tip) ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final locals = [for (final b in model.snap.branches) if (b.kind == FfiBranchKind.local) b.name];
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
    final refs = [...branches, for (final t in model.snap.tags) '$_tagPrefix${t.name}'];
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

// MARK: - Confirmations

/// Dismiss the confirmation as "No" (a discard-edits question keeps editing).
void dismissConfirm(AppModel model) {
  if (model.confirm is DiscardEditsConfirm) model.keepEditing();
  model.openConfirm(null);
}

/// The button that abandons `op`.
String abortLabel(FfiOperation op) => switch (op) {
      FfiOperation_Merge() => tr('Abort merge'),
      FfiOperation_CherryPick() => tr('Abort cherry-pick'),
      FfiOperation_Revert() => tr('Abort revert'),
      FfiOperation_Rebase() => tr('Abort rebase'),
      FfiOperation_Conflicts() => tr('Abort'),
    };

/// What would conflict, for `ResolveConflictsConfirm`.
String _conflictCause(FfiConflictOp op) => switch (op) {
      FfiConflictOp_Merge(:final rev) => tr('Merging “%@” conflicts with your branch.', [rev]),
      FfiConflictOp_CherryPick(:final oid) => tr('Cherry-picking %@ conflicts with HEAD.', [shortSha(oid)]),
      FfiConflictOp_Revert(:final oid) => tr('Reverting %@ conflicts with later changes.', [shortSha(oid)]),
      FfiConflictOp_Rebase() => tr('A commit of the rebase conflicts with the ones before it.'),
      FfiConflictOp_ApplyStash(:final index) => tr('stash@{%u} conflicts with the current commit.', [index]),
    };

/// Destructive actions and the core's questions, as an alert.
class ConfirmHost extends StatefulWidget {
  const ConfirmHost({super.key, required this.confirm});
  final Confirm confirm;

  @override
  State<ConfirmHost> createState() => _ConfirmHostState();
}

class _ConfirmHostState extends State<ConfirmHost> {
  final _focus = FocusNode(debugLabel: 'Confirm');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _run(AppModel model, Confirm confirm) {
    model.openConfirm(null);
    switch (confirm) {
      case DeleteBranchConfirm(:final name):
        model.send(FfiCommand.deleteBranch(name: name));
      case DeleteTagConfirm(:final name):
        model.send(FfiCommand.deleteTag(name: name));
      case DropStashConfirm(:final index, :final oid):
        model.send(FfiCommand.dropStash(index: index, oid: oid));
      case AbortConfirm():
        model.send(const FfiCommand.abort());
      case ResolveConflictsConfirm(:final op):
        model.send(FfiCommand.resolveConflicts(op: op));
      case DeleteWorkspaceConfirm(:final index):
        model.send(FfiCommand.deleteWorkspace(index: index));
      case DiscardFileConfirm(:final path):
        model.send(FfiCommand.discardFile(path: path));
      case DiscardFilesConfirm(:final paths):
        for (final path in paths) {
          model.send(FfiCommand.discardFile(path: path));
        }
      case DiscardHunkConfirm(:final index, :final header):
        model.send(FfiCommand.applyHunk(index: index, header: header, op: FfiHunkOp.discard));
      case DiscardEditsConfirm():
        model.discardEditsAndContinue();
      case AutoStashConfirm(:final target):
        model.send(FfiCommand.autoStash(target: target));
      case ForcePushConfirm(:final branch):
        model.send(FfiCommand.forcePush(branch: branch));
      case ClosePullConfirm(:final number):
        model.send(FfiCommand.closePull(number: number));
    }
  }

  static String _title(Confirm c) => switch (c) {
        DeleteBranchConfirm(:final name) => tr('Delete branch “%@”?', [name]),
        DeleteTagConfirm(:final name) => tr('Delete tag “%@”?', [name]),
        DropStashConfirm(:final index) => tr('Drop stash@{%u}?', [index]),
        AbortConfirm(op: FfiOperation_Merge()) => tr('Abort the merge?'),
        AbortConfirm(op: FfiOperation_CherryPick()) => tr('Abort the cherry-pick?'),
        AbortConfirm(op: FfiOperation_Revert()) => tr('Abort the revert?'),
        AbortConfirm(op: FfiOperation_Rebase()) => tr('Abort the rebase?'),
        AbortConfirm(op: FfiOperation_Conflicts()) => tr('Abort'),
        ResolveConflictsConfirm(:final files) =>
          files == 1 ? tr('Conflicts in 1 file') : tr('Conflicts in %lld files', [files]),
        DeleteWorkspaceConfirm(:final name) => tr('Delete workspace “%@”?', [name]),
        DiscardFileConfirm() || DiscardFilesConfirm() => tr('Discard changes?'),
        DiscardHunkConfirm() => tr('Discard this hunk?'),
        DiscardEditsConfirm() => tr('Discard unsaved edits?'),
        AutoStashConfirm(target: FfiAutoStashTarget_Branch(:final name)) => tr('Switch to “%@”?', [name]),
        AutoStashConfirm(target: FfiAutoStashTarget_Commit()) => tr('Check out this commit?'),
        ForcePushConfirm(:final branch?) => tr('Force push %@?', [branch]),
        ForcePushConfirm() => tr('Force push the branch?'),
        ClosePullConfirm(:final number) => tr('Close pull request #%@?', [number]),
      };

  static String _message(Confirm c) => switch (c) {
        DeleteBranchConfirm() =>
          tr('The branch is deleted locally. Its commits stay reachable from other refs (or the reflog).'),
        DeleteTagConfirm() => tr('The tag is deleted locally.'),
        DropStashConfirm() => tr("The stashed changes are deleted. This can't be undone."),
        AbortConfirm(op: FfiOperation_Merge()) =>
          tr('Your working tree goes back to how it was before the merge, and the prepared message is dropped.'),
        AbortConfirm(op: FfiOperation_Rebase(:final branch)) =>
          tr('“%@” goes back to how it was before the rebase, with your local changes.', [branch]),
        AbortConfirm() =>
          tr('Your working tree goes back to how it was before, and the prepared message is dropped.'),
        ResolveConflictsConfirm(:final op) => '${_conflictCause(op)} ${tr('Nothing has changed yet: stop on the conflicts to resolve them, or cancel.')}',
        DeleteWorkspaceConfirm() => tr('The workspace is removed from Squirken. Its repositories stay on disk.'),
        DiscardFileConfirm(:final path) =>
          tr("Your uncommitted changes to “%@” will be lost. This can't be undone.", [path]),
        DiscardFilesConfirm(:final paths) =>
          tr("Your uncommitted changes to %lld files will be lost. This can't be undone.", [paths.length]),
        DiscardHunkConfirm() =>
          tr("These unstaged lines go back to how they are in the index. This can't be undone."),
        DiscardEditsConfirm(:final path) => tr(
            "Your edits to “%@” haven't been saved. Keep editing to save them, or discard them and continue.", [path]),
        AutoStashConfirm() =>
          tr('It would overwrite your uncommitted changes. Squirken can stash them, check out, then restore them.'),
        ForcePushConfirm() => tr(
            'The remote has commits this branch no longer has (history was rewritten). Forcing replaces them — unless someone pushed since your last fetch.'),
        ClosePullConfirm() => tr('It is closed without being merged. It can be reopened on the forge.'),
      };

  static String _action(Confirm c) => switch (c) {
        DeleteBranchConfirm() || DeleteTagConfirm() || DeleteWorkspaceConfirm() => tr('Delete'),
        DropStashConfirm() => tr('Drop'),
        AbortConfirm(:final op) => abortLabel(op),
        ResolveConflictsConfirm() => tr('Resolve conflicts'),
        DiscardFileConfirm() || DiscardFilesConfirm() || DiscardHunkConfirm() || DiscardEditsConfirm() => tr('Discard'),
        AutoStashConfirm() => tr('Stash & continue'),
        ForcePushConfirm() => tr('Force push'),
        ClosePullConfirm() => tr('Close'),
      };

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final confirm = widget.confirm;
    final destructive = confirm is! AutoStashConfirm && confirm is! ResolveConflictsConfirm;
    final scheme = Theme.of(context).colorScheme;
    void cancel() => dismissConfirm(model);
    void run() => _run(model, confirm);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): cancel,
        // Return answers only a non-destructive question.
        if (!destructive) const SingleActivator(LogicalKeyboardKey.enter): run,
      },
      child: Focus(
        focusNode: _focus,
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  IconTile(_icon(confirm), color: destructive ? Palette.remove : accent(context), size: 40),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_title(confirm),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3, color: scheme.onSurface)),
                      const SizedBox(height: 6),
                      Text(_message(confirm), style: TextStyle(fontSize: 13, height: 1.45, color: secondary(context))),
                    ]),
                  ),
                ]),
              ),
              ModalFooter(children: [
                ModalButton(confirm is DiscardEditsConfirm ? tr('Keep editing') : tr('Cancel'), onPressed: cancel),
                destructive
                    ? ModalButton.destructive(_action(confirm), onPressed: run)
                    : ModalButton.primary(_action(confirm), onPressed: run),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _icon(Confirm c) => switch (c) {
        DeleteBranchConfirm() || DeleteTagConfirm() || DeleteWorkspaceConfirm() || DropStashConfirm() =>
          Icons.delete_outline,
        DiscardFileConfirm() || DiscardFilesConfirm() || DiscardHunkConfirm() || DiscardEditsConfirm() => Icons.undo,
        AbortConfirm() => Icons.merge,
        ResolveConflictsConfirm() => Icons.call_merge,
        AutoStashConfirm() => Icons.archive_outlined,
        ForcePushConfirm() => Icons.warning_amber_rounded,
        ClosePullConfirm() => Icons.block,
      };
}
