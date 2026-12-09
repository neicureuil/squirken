part of '../sheets.dart';

// MARK: - The workspace forms: a new one, and its settings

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
