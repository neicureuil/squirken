/// Pieces shared by the forge views (pull requests, actions): the unlinked placeholder, CI states and their rows.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'diff_pane.dart';
import 'form_kit.dart';
import 'pressable.dart';

/// What a forge view shows when the repository's remote is on no connected account.
class NotLinked extends StatelessWidget {
  const NotLinked({super.key, required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Unavailable(
          icon: icon,
          title: title,
          detail: tr(
              "This repository's remote is on no connected account. Connect its GitHub, Gitea or Azure DevOps account."),
        ),
        ModalButton.primary(tr('Open Integrations'), onPressed: () => model.openSettings(SettingsTab.integrations)),
      ]),
    );
  }
}

/// Open a web page from a forge's text or record.
void openLink(BuildContext context, String url) => AppScope.read(context).send(FfiCommand.openLink(url: url));

IconData checkIcon(FfiCheckState state) => switch (state) {
      FfiCheckState.pending => Icons.schedule,
      FfiCheckState.success => Icons.check_circle_outline,
      FfiCheckState.failure => Icons.error_outline,
      FfiCheckState.skipped => Icons.remove_circle_outline,
    };

/// A CI state as its colored icon.
class CheckIcon extends StatelessWidget {
  const CheckIcon(this.state, {super.key, this.size = 16});
  final FfiCheckState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      FfiCheckState.pending => Palette.warn,
      FfiCheckState.success => Palette.add,
      FfiCheckState.failure => Palette.remove,
      FfiCheckState.skipped => faintText(context),
    };
    return Icon(checkIcon(state), size: size, color: color);
  }
}

/// A pull request's checks together, as a chip.
class ChecksChip extends StatelessWidget {
  const ChecksChip(this.checks, {super.key});
  final FfiCheckState checks;

  @override
  Widget build(BuildContext context) {
    final text = switch (checks) {
      FfiCheckState.pending => tr('Checks running'),
      FfiCheckState.success || FfiCheckState.skipped => tr('Checks passed'),
      FfiCheckState.failure => tr('Checks failed'),
    };
    return MetaChip(icon: checkIcon(checks), text: text, mono: false);
  }
}

/// A check, job or step: its state, name and detail; a click runs `onTap`, else opens its page.
class CheckLine extends StatelessWidget {
  const CheckLine({
    super.key,
    required this.state,
    required this.name,
    this.detail = '',
    this.url,
    this.leading,
    this.onTap,
    this.indent = 0,
  });
  final FfiCheckState state;
  final String name;
  final String detail;
  final String? url;
  final Widget? leading;
  final VoidCallback? onTap;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final faint = faintText(context);
    return Padding(
      padding: EdgeInsets.only(left: 12 + indent, right: 12),
      child: Pressable(
        onTap: onTap ?? (url == null ? null : () => openLink(context, url)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            if (leading case final leading?) ...[leading, const SizedBox(width: 4)],
            CheckIcon(state),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(detail,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: faint)),
            ),
            if (url != null)
              onTap == null
                  ? Icon(Icons.open_in_new, size: 14, color: faint)
                  : IconButton(
                      icon: const Icon(Icons.open_in_new, size: 14),
                      color: faint,
                      tooltip: tr('Open in browser'),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(2),
                      onPressed: () => openLink(context, url),
                    ),
          ]),
        ),
      ),
    );
  }
}
