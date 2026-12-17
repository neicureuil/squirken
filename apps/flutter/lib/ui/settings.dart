/// Settings (a modal): a two-pane panel — sections
/// on the left (General, Identity, Appearance, Integrations), the selected one on the
/// right as grouped rows.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'pressable.dart';
import 'form_kit.dart';
import 'sheets.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  static (IconData, String) _describe(SettingsTab tab) => switch (tab) {
        SettingsTab.general => (Icons.tune, tr('How Squirken behaves.')),
        SettingsTab.identity => (Icons.person_outline, tr('The name and email your commits are signed with.')),
        SettingsTab.appearance => (Icons.palette_outlined, tr('How Squirken looks.')),
        SettingsTab.integrations => (Icons.hub_outlined, tr('Hosting accounts to browse and clone repositories.')),
      };

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final tab = model.settingsTab;
    final scheme = Theme.of(context).colorScheme;
    final (_, about) = _describe(tab);
    return SizedBox(
      width: 780,
      height: 540,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Sections
        Container(
          width: 210,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            border: Border(right: BorderSide(color: scheme.outlineVariant)),
          ),
          padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
              child: Text(tr('Settings'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
            for (final t in SettingsTab.values) _NavItem(tab: t, icon: _describe(t).$1),
          ]),
        ),
        // The selected section
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 20, 14, 16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tab.label, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.2)),
                    const SizedBox(height: 4),
                    Text(about, style: TextStyle(fontSize: 12.5, color: secondary(context))),
                  ]),
                ),
                CloseButtonSmall(onPressed: () => model.openSheet(null)),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 4, 28, 28),
                child: switch (tab) {
                  SettingsTab.general => const _GeneralTab(),
                  SettingsTab.identity => const _IdentityTab(),
                  SettingsTab.appearance => const _AppearanceTab(),
                  SettingsTab.integrations => const _IntegrationsTab(),
                },
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// A section in the left column.
class _NavItem extends StatelessWidget {
  const _NavItem({required this.tab, required this.icon});
  final SettingsTab tab;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final on = model.settingsTab == tab;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: on ? selectionColor(context) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            model.settingsTab = tab;
            model.changed();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(children: [
              Icon(icon, size: 17, color: on ? accent(context) : secondary(context)),
              const SizedBox(width: 10),
              Text(tab.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ]),
          ),
        ),
      ),
    );
  }
}

// MARK: - Identity

class _IdentityTab extends StatelessWidget {
  const _IdentityTab();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([model.identityName, model.identityEmail]),
      builder: (context, _) {
        final form = model.identityForm;
        final valid = form.name.isNotEmpty && form.email.isNotEmpty;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // How commits will read.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: separator(context)),
            ),
            child: Row(children: [
              Avatar(form.name.isEmpty ? '?' : form.name, size: 42),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(form.name.isEmpty ? tr('Name') : form.name,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(form.email.isEmpty ? tr('Email') : form.email,
                      style: TextStyle(fontSize: 12.5, color: secondary(context))),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          SheetField(controller: model.identityName, label: tr('Name'), icon: Icons.person_outline),
          const SizedBox(height: 14),
          SheetField(controller: model.identityEmail, label: tr('Email'), icon: Icons.alternate_email),
          const SizedBox(height: 10),
          Text(
            tr("Written to the open repository's git config, and used as the default everywhere else. A workspace can override it."),
            style: TextStyle(fontSize: 11.5, height: 1.4, color: secondary(context)),
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: ModalButton.primary(
              tr('Save identity'),
              onPressed: valid ? () => model.send(FfiCommand.saveIdentity(identity: form)) : null,
            ),
          ),
        ]);
      },
    );
  }
}

// MARK: - General

class _GeneralTab extends StatelessWidget {
  const _GeneralTab();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final prefs = model.prefs;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(tr('Workspace')),
      SettingsCard(children: [
        SettingsRow(
          title: tr('Deep folder scan'),
          subtitle: tr('Look for repositories at any depth when scanning a folder, not just 3 levels down. Slower on large folders.'),
          trailing: Switch(value: prefs.deepScan, onChanged: (v) => prefs.deepScan = v),
        ),
      ]),
      const SizedBox(height: 24),
      SectionTitle(tr('Remotes')),
      SettingsCard(children: [
        SettingsRow(
          title: tr('Prune on fetch'),
          subtitle: tr('Remove remote branches that were deleted on the remote when fetching or pulling.'),
          trailing: Switch(
            value: model.snap.fetchPrune,
            onChanged: (v) => model.send(FfiCommand.setFetchPrune(on_: v)),
          ),
        ),
      ]),
      const SizedBox(height: 24),
      SectionTitle(tr('Updates')),
      const _UpdateCard(),
    ]);
  }
}

/// This app's version, the last update check and its action (check, or install what it found).
class _UpdateCard extends StatelessWidget {
  const _UpdateCard();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final update = model.snap.update;
    final state = update.state;
    final release = update.release;
    final checking = state is FfiUpdateState_Checking;
    final busy = state is FfiUpdateState_Downloading || state is FfiUpdateState_Installing;
    final status = switch (state) {
      FfiUpdateState_Checking() => tr('Checking for updates…'),
      FfiUpdateState_UpToDate() => tr('Squirken is up to date.'),
      _ when release != null => tr('Version %@ is available.', [release.version]),
      _ => null,
    };
    return SettingsCard(children: [
      SettingsRow(
        title: tr('Squirken %@', [update.currentVersion]),
        subtitle: status,
        trailing: release != null && !checking
            ? ModalButton.primary(tr('Install %@', [release.version]),
                onPressed: busy ? null : () => model.openSheet(const UpdateSheet()))
            : ModalButton(tr('Check for updates'),
                onPressed: checking ? null : () => model.send(const FfiCommand.checkForUpdates(interactive: true))),
      ),
      if (busy || state is FfiUpdateState_Failed)
        Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 12), child: UpdateProgress(state)),
    ]);
  }
}

// MARK: - Appearance

class _AppearanceTab extends StatelessWidget {
  const _AppearanceTab();

  @override
  Widget build(BuildContext context) {
    final prefs = AppScope.of(context).prefs;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(tr('Theme')),
      Row(children: [
        for (final (mode, label) in [
          (ThemeMode.system, tr('System')),
          (ThemeMode.light, tr('Light')),
          (ThemeMode.dark, tr('Dark')),
        ]) ...[
          if (mode != ThemeMode.system) const SizedBox(width: 12),
          Expanded(
            child: _ThemeTile(
              mode: mode,
              label: label,
              selected: prefs.theme == mode,
              onTap: () => prefs.theme = mode,
            ),
          ),
        ],
      ]),
      const SizedBox(height: 24),
      SectionTitle(tr('Language')),
      SettingsCard(children: [
        SettingsRow(
          title: tr('Language'),
          trailing: SegmentedChoice<AppLanguage>(
            options: [
              (AppLanguage.system, tr('System')),
              (AppLanguage.en, 'English'),
              (AppLanguage.fr, 'Français'),
            ],
            selected: prefs.language,
            onChanged: (v) => prefs.language = v,
          ),
        ),
      ]),
      const SizedBox(height: 24),
      SectionTitle(tr('Commit graph')),
      SettingsCard(children: [
        SettingsRow(
          title: tr('Column separators in the commit graph'),
          trailing: Switch(value: prefs.graphSeparators, onChanged: (v) => prefs.graphSeparators = v),
        ),
        SettingsRow(
          title: tr('Graph columns'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final c in GraphColumn.values)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: _TogglePill(
                  label: c.label,
                  on: prefs.showsColumn(c),
                  onTap: () => prefs.setColumnShown(c, !prefs.showsColumn(c)),
                ),
              ),
          ]),
        ),
      ]),
      const SizedBox(height: 24),
      SectionTitle(tr('Files')),
      SettingsCard(children: [
        SettingsRow(
          title: tr('Show changed files as a tree'),
          subtitle: tr('Folders instead of a flat list, in the inspector.'),
          trailing: Switch(value: prefs.fileTree, onChanged: (v) => prefs.fileTree = v),
        ),
      ]),
    ]);
  }
}

/// A theme choice drawn as a tiny window in that theme (half and half for
/// "System").
class _ThemeTile extends StatelessWidget {
  const _ThemeTile({required this.mode, required this.label, required this.selected, required this.onTap});
  final ThemeMode mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final light = buildTheme(Brightness.light).colorScheme;
    final dark = buildTheme(Brightness.dark).colorScheme;
    Widget preview(ColorScheme s) => Container(
          color: s.surface,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 26, color: s.surfaceContainerLow),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final w in [0.8, 0.55, 0.7, 0.45])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(children: [
                        Container(width: 5, height: 5, decoration: BoxDecoration(color: s.primary, shape: BoxShape.circle)),
                        const SizedBox(width: 5),
                        Flexible(
                          child: FractionallySizedBox(
                            widthFactor: w,
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(color: s.outlineVariant, borderRadius: BorderRadius.circular(2)),
                            ),
                          ),
                        ),
                      ]),
                    ),
                ]),
              ),
            ),
          ]),
        );
    final picture = switch (mode) {
      ThemeMode.light => preview(light),
      ThemeMode.dark => preview(dark),
      ThemeMode.system => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: ClipRect(child: OverflowBox(alignment: Alignment.centerLeft, maxWidth: double.infinity, child: SizedBox(width: 140, child: preview(light))))),
          Expanded(child: ClipRect(child: OverflowBox(alignment: Alignment.centerRight, maxWidth: double.infinity, child: SizedBox(width: 140, child: preview(dark))))),
        ]),
    };
    return Pressable(
        onTap: onTap,
        selected: selected,
        radius: 10,
        child: Column(children: [
          Container(
            height: 78,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? accent(context) : separator(context),
                width: selected ? 2 : 1,
              ),
            ),
            child: ClipRRect(borderRadius: BorderRadius.circular(selected ? 8 : 9), child: picture),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (selected) ...[Icon(Icons.check_circle, size: 14, color: accent(context)), const SizedBox(width: 5)],
            Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
          ]),
        ]),
    );
  }
}

/// An on/off pill (a graph column).
class _TogglePill extends StatelessWidget {
  const _TogglePill({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = accent(context);
    return Pressable(
        onTap: onTap,
        checked: on,
        radius: 14,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: on ? c.withValues(alpha: 0.12) : null,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? c.withValues(alpha: 0.45) : separator(context)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (on) ...[Icon(Icons.check, size: 13, color: c), const SizedBox(width: 4)],
            Text(label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: on ? c : secondary(context))),
          ]),
        ),
    );
  }
}

// MARK: - Integrations

class _IntegrationsTab extends StatelessWidget {
  const _IntegrationsTab();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final snap = model.snap;
    final caption = TextStyle(fontSize: 11.5, height: 1.4, color: secondary(context));
    return ListenableBuilder(
      listenable: Listenable.merge([model.forgeToken, model.forgeUrl]),
      builder: (context, _) {
        final kind = model.forgeKind;
        // Gitea needs its server, Azure DevOps its organization.
        final needsUrl = kind != FfiForgeKind.github;
        final canConnect = model.forgeToken.text.isNotEmpty &&
            !(needsUrl && model.forgeUrl.text.isEmpty) &&
            !snap.forgeConnecting;
        void connect() {
          if (!canConnect) return;
          model.send(FfiCommand.connectForge(
            kind: kind,
            url: needsUrl ? model.forgeUrl.text : null,
            token: model.forgeToken.text,
          ));
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle(tr('Accounts')),
          if (snap.forges.isEmpty)
            SettingsCard(children: [
              SettingsRow(
                leading: Icon(Icons.cloud_off_outlined, size: 20, color: secondary(context)),
                title: tr('No accounts yet.'),
              ),
            ])
          else
            SettingsCard(children: [
              for (final forge in snap.forges)
                SettingsRow(
                  leading: _ProviderBadge(forge.kind),
                  title: forge.login.isEmpty ? forge.label : forge.login,
                  subtitle: '${forgeKindLabel(forge.kind)} · ${forgeHost(forge)}',
                  trailing: TextButton(
                    style: TextButton.styleFrom(foregroundColor: Palette.remove),
                    onPressed: () => model.send(FfiCommand.disconnectForge(account: forge.id)),
                    child: Text(tr('Disconnect')),
                  ),
                ),
            ]),
          const SizedBox(height: 24),
          SectionTitle(tr('Add an account')),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: separator(context)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Text(tr('Provider'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                const Spacer(),
                SegmentedChoice<FfiForgeKind>(
                  options: [for (final k in FfiForgeKind.values) (k, forgeKindLabel(k))],
                  selected: model.forgeKind,
                  onChanged: (v) {
                    model.forgeKind = v;
                    model.changed();
                  },
                ),
              ]),
              const SizedBox(height: 8),
              Text(
                switch (kind) {
                  FfiForgeKind.github => tr("Personal access token (repo scope). It's stored in the OS keychain."),
                  FfiForgeKind.gitea =>
                    tr('Self-hosted Gitea, Forgejo or Codeberg. The token is stored in the OS keychain.'),
                  FfiForgeKind.azureDevOps => tr(
                      'Azure DevOps Services or Server. The personal access token needs the Code (Read) and Build (Read & execute) scopes; it is stored in the OS keychain.'),
                },
                style: caption,
              ),
              const SizedBox(height: 14),
              if (needsUrl) ...[
                SheetField(
                  controller: model.forgeUrl,
                  label: kind == FfiForgeKind.azureDevOps ? tr('Organization') : tr('Server URL'),
                  hint: kind == FfiForgeKind.azureDevOps ? 'https://dev.azure.com/my-org' : 'https://codeberg.org',
                  icon: kind == FfiForgeKind.azureDevOps ? Icons.apartment_outlined : Icons.dns_outlined,
                ),
                const SizedBox(height: 12),
              ],
              SheetField(
                controller: model.forgeToken,
                label: kind == FfiForgeKind.gitea ? tr('Access token') : tr('Personal access token'),
                hint: kind == FfiForgeKind.github ? 'ghp_…' : null,
                icon: Icons.key_outlined,
                obscure: true,
                onSubmitted: (_) => connect(),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: ModalButton.primary(
                  snap.forgeConnecting ? tr('Checking…') : tr('Connect'),
                  icon: Icons.link,
                  onPressed: canConnect ? connect : null,
                ),
              ),
            ]),
          ),
        ]);
      },
    );
  }
}

/// The provider of a hosting account as a small lettered tile.
class _ProviderBadge extends StatelessWidget {
  const _ProviderBadge(this.kind);
  final FfiForgeKind kind;

  @override
  Widget build(BuildContext context) {
    final github = kind == FfiForgeKind.github;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: switch (kind) {
          FfiForgeKind.github => scheme.onSurface,
          FfiForgeKind.gitea => Palette.add,
          FfiForgeKind.azureDevOps => Palette.rename,
        },
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        switch (kind) { FfiForgeKind.github => 'GH', FfiForgeKind.gitea => 'Gt', FfiForgeKind.azureDevOps => 'Az' },
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: github ? scheme.surface : scheme.onPrimary),
      ),
    );
  }
}
