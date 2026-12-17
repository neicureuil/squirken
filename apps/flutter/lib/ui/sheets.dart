/// Every form sheet and confirmation: the shared `SheetForm` frame, the
/// update and credentials prompts here; the forms by area in `sheets/`
/// (refs, workspaces, clone and accounts, pull requests and workflows) and
/// `ConfirmHost` (one dialog per `Confirm`). Settings and the rebase editor
/// live in `settings.dart` and `rebase_sheet.dart`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../bridge.dart';
import '../core_text.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'forge_kit.dart';
import 'form_kit.dart';
import 'graph/graph_layout.dart';
import 'markdown_view.dart';
import 'picker.dart';
import 'rebase_sheet.dart';
import 'settings.dart';
import 'workspace_look.dart';

part 'sheets/confirm_host.dart';
part 'sheets/forge_sheets.dart';
part 'sheets/pull_sheets.dart';
part 'sheets/ref_sheets.dart';
part 'sheets/workspace_sheets.dart';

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
      NewWorktreeSheet(:final branch, :final from) => NewWorktreeForm(key: key, branch: branch, from: from),
      RemoveWorktreeSheet(:final worktree) => RemoveWorktreeForm(key: key, worktree: worktree),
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
          SelectionArea(child: MarkdownView(release.notes, onLink: (url) => openLink(context, url))),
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
