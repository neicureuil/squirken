/// The actions view (⌘6): the repository's CI runs on its forge, the one picked with its jobs, and manual runs.
library;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/app_model.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'diff_pane.dart';
import 'form_kit.dart';
import 'forge_kit.dart';
import 'shell.dart';

extension on FfiWorkflowRun {
  /// What a run is shown as: its title, else its workflow's name.
  String get heading => title.isEmpty ? workflow : title;
}

/// The runs beside the run shown; without a connected account, how to get one.
class ActionsView extends StatelessWidget {
  const ActionsView({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final linked = AppScope.select(context, (m) => m.snap.actions != null);
    if (!linked) return NotLinked(icon: Icons.play_circle_outline, title: tr('No actions to show'));
    final prefs = model.prefs;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Resizable(
        width: prefs.pullsListWidth,
        min: 260,
        max: 560,
        dividerAfter: true,
        onEnd: (w) => prefs
          ..pullsListWidth = w
          ..saveWidths(),
        child: const _RunList(),
      ),
      const Expanded(child: _RunDetailPane()),
    ]);
  }
}

/// A workflow filter, then the latest runs, newest first.
class _RunList extends StatelessWidget {
  const _RunList();

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final (runs, workflows, filter, loading, selected) = AppScope.select(
      context,
      (m) => (m.shownRuns, m.workflows, m.runsWorkflow, m.snap.actions?.loading ?? false, m.snap.actions?.selected),
    );
    final runnable = workflows.any((w) => w.dispatchable);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HeaderBar(children: [
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: filter,
              isExpanded: true,
              isDense: true,
              style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface),
              onChanged: model.showRunsOf,
              items: [
                DropdownMenuItem(value: null, child: Text(tr('All workflows'))),
                for (final w in workflows)
                  DropdownMenuItem(value: w.key, child: Text(w.name, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
        ),
        ChromeButton(
          label: tr('Refresh'),
          icon: Icons.refresh,
          showLabel: false,
          quiet: true,
          tooltip: tr('Refresh'),
          onPressed: loading ? null : () => model.send(const FfiCommand.refreshActions(workflows: true)),
        ),
        ChromeButton(
          label: tr('Run workflow…'),
          icon: Icons.play_arrow,
          showLabel: false,
          quiet: true,
          tooltip: tr('Run workflow…'),
          onPressed: runnable ? () => model.openSheet(RunWorkflowSheet(workflow: _workflowId(workflows, filter))) : null,
        ),
      ]),
      const Divider(height: 1),
      if (loading) const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: runs.isEmpty
            ? Unavailable(icon: Icons.play_circle_outline, title: loading ? tr('Loading…') : tr('No runs yet'))
            : ListView.builder(
                padding: const EdgeInsets.all(6),
                itemCount: runs.length,
                itemBuilder: (_, i) =>
                    _RunRow(key: ValueKey('run:${runs[i].id}'), run: runs[i], selected: runs[i].id == selected),
              ),
      ),
    ]);
  }

  /// The filtered workflow's id, when it runs by hand.
  static String? _workflowId(List<FfiWorkflow> workflows, String? key) =>
      workflows.where((w) => w.key == key && w.dispatchable).firstOrNull?.id;
}

class _RunRow extends StatelessWidget {
  const _RunRow({super.key, required this.run, required this.selected});
  final FfiWorkflowRun run;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final caption = TextStyle(fontSize: 11.5, color: faintText(context));
    return Material(
      color: selected ? selectionColor(context) : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => model.selectRun(run.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CheckIcon(run.state, size: 15),
              const SizedBox(width: 7),
              Expanded(
                child: Text(run.heading,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.3)),
              ),
            ]),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 22),
              child: Text(
                [run.workflow, '#${run.number}', if (run.actor.isNotEmpty) run.actor, Fmt.relative(run.updated)]
                    .join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: caption,
              ),
            ),
            if (run.branch.isNotEmpty) ...[
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.only(left: 22),
                child: Text(run.branch,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: monoStyle(context, size: 11, color: secondary(context))),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// The run picked, or a hint to pick one.
class _RunDetailPane extends StatelessWidget {
  const _RunDetailPane();

  @override
  Widget build(BuildContext context) {
    final (selected, detail) = AppScope.select(context, (m) => (m.snap.actions?.selected, m.runDetail));
    if (selected == null) return Unavailable(icon: Icons.play_circle_outline, title: tr('Select a run to see it'));
    if (detail == null || detail.run.id != selected) return const Center(child: CircularProgressIndicator());
    return _RunDetailView(key: ValueKey('run-detail:$selected'), detail: detail);
  }
}

/// The header and actions, then the jobs, each unfolding into its steps.
class _RunDetailView extends StatefulWidget {
  const _RunDetailView({super.key, required this.detail});
  final FfiRunDetail detail;

  @override
  State<_RunDetailView> createState() => _RunDetailViewState();
}

class _RunDetailViewState extends State<_RunDetailView> {
  /// The jobs unfolded, by name (a re-read run may reorder them); the failed ones start unfolded.
  late final Set<String> _expanded = {
    for (final job in widget.detail.jobs)
      if (job.state == FfiCheckState.failure) job.name,
  };

  @override
  Widget build(BuildContext context) {
    final d = widget.detail;
    final items = <Widget Function()>[
      () => _Header(run: d.run),
      () => const Divider(height: 1),
      () => Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Text(
              '${tr('Jobs').toUpperCase()}  ${d.jobs.length}',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: faintText(context)),
            ),
          ),
      if (d.jobs.isEmpty)
        () => Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(tr('No jobs yet'), style: TextStyle(fontSize: 12, color: secondary(context))),
            ),
      for (final job in d.jobs) ...[
        () => CheckLine(
              state: job.state,
              name: job.name,
              url: job.url,
              leading: job.steps.isEmpty
                  ? null
                  : Icon(_expanded.contains(job.name) ? Icons.expand_more : Icons.chevron_right,
                      size: 16, color: faintText(context)),
              onTap: job.steps.isEmpty
                  ? null
                  : () => setState(
                      () => _expanded.contains(job.name) ? _expanded.remove(job.name) : _expanded.add(job.name)),
            ),
        if (_expanded.contains(job.name))
          for (final step in job.steps) () => CheckLine(state: step.state, name: step.name, indent: 24),
      ],
      () => const SizedBox(height: 24),
    ];
    return ListView.builder(itemCount: items.length, itemBuilder: (_, i) => items[i]());
  }
}

/// Title, state, who, workflow and branch, and what can be done to the run.
class _Header extends StatelessWidget {
  const _Header({required this.run});
  final FfiWorkflowRun run;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.read(context);
    final actions = AppScope.select(context, (m) => m.snap.actions);
    final acting = actions?.acting ?? true;
    final running = run.state == FfiCheckState.pending;
    final caption = TextStyle(fontSize: 12, color: faintText(context));
    final stateText = switch (run.state) {
      FfiCheckState.pending => tr('Running'),
      FfiCheckState.success => tr('Succeeded'),
      FfiCheckState.failure => tr('Failed'),
      FfiCheckState.skipped => tr('Cancelled or skipped'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: CheckIcon(run.state, size: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText('${run.heading}  #${run.number}',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: -0.2)),
          ),
        ]),
        if (run.actor.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            Avatar(run.actor, size: 22),
            const SizedBox(width: 8),
            Flexible(
              child: Text(run.actor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 6),
            Text('· ${Fmt.relative(run.updated)}', style: caption),
          ]),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          MetaChip(icon: checkIcon(run.state), text: stateText, mono: false),
          MetaChip(icon: Icons.play_circle_outline, text: run.workflow, mono: false),
          if (run.branch.isNotEmpty) MetaChip(icon: Icons.call_split, text: run.branch),
          if (run.event.isNotEmpty) MetaChip(icon: Icons.bolt, text: run.event),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (running && actions?.cancel == true)
            ModalButton(tr('Cancel run'),
                icon: Icons.stop_circle_outlined,
                onPressed: acting ? null : () => model.send(FfiCommand.cancelRun(id: run.id))),
          if (!running && run.state == FfiCheckState.failure && actions?.rerunFailed == true)
            ModalButton.primary(tr('Re-run failed jobs'),
                icon: Icons.replay,
                onPressed: acting ? null : () => model.send(FfiCommand.rerunRun(id: run.id, failedOnly: true))),
          if (!running && actions?.rerunAll == true)
            ModalButton(tr('Re-run all jobs'),
                icon: Icons.replay,
                onPressed: acting ? null : () => model.send(FfiCommand.rerunRun(id: run.id, failedOnly: false))),
          if (run.url.isNotEmpty)
            ModalButton(tr('Open in browser'),
                icon: Icons.open_in_new, iconOnly: true, onPressed: () => openLink(context, run.url)),
        ]),
      ]),
    );
  }
}
