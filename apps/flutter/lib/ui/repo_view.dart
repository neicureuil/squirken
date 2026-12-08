/// The repo screen's center column: the filter bar and the
/// commit graph, or the diff a file click pushes over it (Back / Esc returns
/// to the graph).
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'diff_pane.dart';
import 'graph/graph_view.dart';
import 'motion.dart';
import 'shell.dart';

/// Merge banner, then the graph (under the filter bar) or the pushed diff.
class RepoView extends StatelessWidget {
  const RepoView({super.key});

  static const _diffKey = ValueKey('diff');

  @override
  Widget build(BuildContext context) {
    final diffFocus = AppScope.select(context, (m) => m.diffFocus);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const OngoingBanner(),
      // The diff is pushed over the graph from the trailing side, and pops
      // back the other way.
      Expanded(
        child: ViewSwitcher(
          slide: (child) => child.key == _diffKey ? 0.03 : -0.03,
          child: diffFocus
              ? const DiffPane(key: _diffKey)
              : const Column(
                  key: ValueKey('graph'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [FindBar(), FilterBar(), Expanded(child: GraphView())],
                ),
        ),
      ),
    ]);
  }
}

/// Shown while the graph is filtered (hidden or soloed branches): a lightly
/// accent-tinted strip with "Show all branches".
class FilterBar extends StatelessWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (hidden, solo) = AppScope.select(context, (m) => (m.snap.refFilter.hidden, m.snap.refFilter.solo));
    if (hidden.isEmpty && solo.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: accent(context).withValues(alpha: 0.06),
        border: Border(bottom: BorderSide(color: separator(context))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(children: [
        Icon(Icons.filter_list, size: 15, color: accent(context)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(_description(hidden, solo),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
        ),
        const SizedBox(width: 8),
        ChromeButton(
          label: tr('Show all branches'),
          color: accent(context),
          height: 24,
          fontSize: 11.5,
          onPressed: () => model.send(const FfiCommand.clearRefFilter()),
        ),
      ]),
    );
  }

  static String _description(List<String> hidden, List<String> solo) {
    if (solo.isNotEmpty) {
      final names = solo.map((r) => r.replaceAll('refs/heads/', '').replaceAll('refs/remotes/', ''));
      return tr('Showing only %@ and the current branch', [names.join(', ')]);
    }
    return hidden.length == 1 ? tr('1 branch hidden') : tr('%lld branches hidden', [hidden.length]);
  }
}

/// Find in the graph (⌘F): a field over the graph. The loaded commits whose
/// summary, author or SHA match stay bright, the others dim; Return /
/// ⇧Return (or the arrows) jump to the next / previous match, Esc closes.
class FindBar extends StatelessWidget {
  const FindBar({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    // Only the find state: a keystroke rebuilds this bar and the rows whose
    // dimming changes, not the window.
    final (open, active, matches, position) =
        AppScope.select(context, (m) => (m.findOpen, m.findActive, m.findRows.length, m.findPosition));
    return Collapse(open: open, builder: () => [_bar(context, model, active, matches, position)]);
  }

  Widget _bar(BuildContext context, AppModel model, bool active, int matches, int position) {
    final dim = Theme.of(context).colorScheme.outline;
    return Container(
      height: 34,
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: separator(context)))),
      padding: const EdgeInsets.only(left: 14, right: 8),
      child: Row(children: [
        Icon(Icons.search, size: 15, color: secondary(context)),
        const SizedBox(width: 8),
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter, shift: true): () => model.findStep(-1),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () => model.findStep(1),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () => model.findStep(-1),
            },
            child: TextField(
              controller: model.findQuery,
              focusNode: model.findFocus,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration.collapsed(
                hintText: tr('Find a commit: message, author or SHA'),
                hintStyle: TextStyle(fontSize: 13, color: dim),
              ),
              onChanged: (_) => model.changed(),
              // Return jumps to the next match and keeps the field focused.
              onEditingComplete: () => model.findStep(1),
            ),
          ),
        ),
        if (active) ...[
          const SizedBox(width: 8),
          Text(
            matches == 0
                ? tr('No match')
                : position < 0
                    ? '$matches'
                    : tr('%lld / %lld', [position + 1, matches]),
            style: TextStyle(
              fontSize: 11.5,
              color: matches == 0 ? warnText(context) : dim,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        const SizedBox(width: 6),
        _FindButton(
          icon: Icons.keyboard_arrow_up,
          tooltip: tr('Previous match'),
          onTap: matches == 0 ? null : () => model.findStep(-1),
        ),
        _FindButton(
          icon: Icons.keyboard_arrow_down,
          tooltip: tr('Next match'),
          onTap: matches == 0 ? null : () => model.findStep(1),
        ),
        _FindButton(icon: Icons.close, tooltip: tr('Close (Esc)'), onTap: model.closeFind),
      ]),
    );
  }
}

class _FindButton extends StatelessWidget {
  const _FindButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(icon, size: 16, color: secondary(context).withValues(alpha: onTap == null ? 0.4 : 1)),
          ),
        ),
      );
}
