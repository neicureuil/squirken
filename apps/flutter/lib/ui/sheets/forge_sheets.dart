part of '../sheets.dart';

// MARK: - Clone, and the hosting accounts it browses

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
