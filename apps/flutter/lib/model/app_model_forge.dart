part of 'app_model.dart';

/// The open repository's pull requests and CI runs, on the account that hosts it.
mixin _Forge on _ModelBase {
  // MARK: Pull requests

  /// The open pull requests, and the merged and closed ones once listed (pulled when `pullsRev` moves).
  List<FfiPullRequest> openPulls = const [];
  List<FfiPullRequest> closedPulls = const [];

  /// The detail of the pull request shown (pulled when `pullRev` moves).
  FfiPullDetail? pullDetail;

  /// The pull requests view lists the merged and closed ones rather than the open ones.
  bool pullsClosed = false;

  final _pullsLoad = Latest();
  final _pullLoad = Latest();

  List<FfiPullRequest> get shownPulls => pullsClosed ? closedPulls : openPulls;

  /// List the open pull requests, or the merged and closed ones (read once asked).
  void showClosedPulls(bool closed) {
    pullsClosed = closed;
    if (closed && snap.pulls?.closedLoaded != true) send(const FfiCommand.refreshPulls(closed: true));
    notifyListeners();
  }

  void selectPull(int? number) => send(FfiCommand.selectPull(number: number));

  void _refreshPulls() {
    if (snap.pulls != null) send(FfiCommand.refreshPulls(closed: pullsClosed));
  }

  Future<void> _loadPulls() => _load(_pullsLoad, () async {
        final open = await core.pullRequests(closed: false);
        final closed =
            snap.pulls?.closedLoaded == true ? await core.pullRequests(closed: true) : const <FfiPullRequest>[];
        return (open, closed);
      }, ((List<FfiPullRequest>, List<FfiPullRequest>) lists) {
        openPulls = lists.$1;
        closedPulls = lists.$2;
      });

  Future<void> _loadPullDetail() => _load(_pullLoad, core.pullDetail, (FfiPullDetail? detail) => pullDetail = detail);

  // MARK: Actions

  /// The active workflows and the latest runs (pulled when `actionsRev` moves).
  List<FfiWorkflow> workflows = const [];
  List<FfiWorkflowRun> runs = const [];

  /// The jobs of the run shown (pulled when `runRev` moves).
  FfiRunDetail? runDetail;

  /// The runs listed are this workflow's (`FfiWorkflow.key`); `null`: every workflow's.
  String? runsWorkflow;

  final _actionsLoad = Latest();
  final _runLoad = Latest();

  /// When a workflow was last started: its run shows up on the forge a few seconds later.
  DateTime? _dispatchedAt;

  List<FfiWorkflowRun> get shownRuns =>
      runsWorkflow == null ? runs : runs.where((r) => r.key == runsWorkflow).toList();

  void showRunsOf(String? workflow) {
    runsWorkflow = workflow;
    notifyListeners();
  }

  void selectRun(int? id) => send(FfiCommand.selectRun(id: id));

  void dispatchWorkflow(String workflow, String reference, List<FfiInputValue> inputs) {
    _dispatchedAt = DateTime.now();
    send(FfiCommand.dispatchWorkflow(workflow: workflow, reference: reference, inputs: inputs));
  }

  /// Re-list the runs, and the workflows when `workflows`.
  void _refreshActions({bool workflows = true}) {
    if (snap.actions != null) send(FfiCommand.refreshActions(workflows: workflows));
  }

  /// Whether the runs shown may still change: one is running, or one was just started.
  bool get _runsMoving {
    final started = _dispatchedAt;
    if (started != null && DateTime.now().difference(started) < const Duration(minutes: 1)) return true;
    return runs.any((r) => r.state == FfiCheckState.pending) || runDetail?.run.state == FfiCheckState.pending;
  }

  Future<void> _loadActions() => _load(_actionsLoad, () async {
        final list = await core.workflows();
        final latest = await core.workflowRuns();
        return (list, latest);
      }, ((List<FfiWorkflow>, List<FfiWorkflowRun>) loaded) {
        workflows = loaded.$1;
        runs = loaded.$2;
        if (runsWorkflow != null && !workflows.any((w) => w.key == runsWorkflow)) runsWorkflow = null;
      });

  Future<void> _loadRunDetail() => _load(_runLoad, core.runDetail, (FfiRunDetail? detail) => runDetail = detail);
}
