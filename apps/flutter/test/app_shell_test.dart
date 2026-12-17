// The whole window over a fake core (no Rust library): the overview and the
// repo screen build, and `AppScope.select` rebuilds a widget only when what
// it selected changes.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:squirken/bridge.dart';
import 'package:squirken/main.dart';
import 'package:squirken/model/app_model.dart';
import 'package:squirken/model/prefs.dart';
import 'package:squirken/model/scope.dart';
import 'package:squirken/ui/diff_pane.dart';
import 'package:squirken/ui/syntax_controller.dart';
import 'package:squirken/ui/workspace_rail.dart';

FfiSnapshot snapshot({
  int revision = 1,
  FfiRepoInfo? repo,
  FfiSelection selection = const FfiSelection.none(),
  FfiEditSession? edit,
  FfiDiffRequest? diffRequest,
  FfiFileBrowser? files,
  int filesRev = 1,
  int fileRev = 1,
  FfiPulls? pulls,
  int pullsRev = 1,
  int pullRev = 1,
  FfiActions? actions,
  int runRev = 1,
  FfiUpdate update =
      const FfiUpdate(state: FfiUpdateState.idle(), currentVersion: '0.0.3', canInstall: false),
  List<FfiWorkspace> workspaces = const [FfiWorkspace(name: 'Work', repos: ['/r/demo'])],
}) =>
    FfiSnapshot(
      revision: BigInt.from(revision),
      graphRev: BigInt.one,
      diffRev: BigInt.one,
      refsRev: BigInt.from(revision),
      statusRev: BigInt.from(revision),
      detailsRev: BigInt.one,
      changesRev: BigInt.one,
      filesRev: BigInt.from(filesRev),
      fileRev: BigInt.from(fileRev),
      pullsRev: BigInt.from(pullsRev),
      pullRev: BigInt.from(pullRev),
      actionsRev: BigInt.one,
      runRev: BigInt.from(runRev),
      workspaces: workspaces,
      activeWorkspace: 0,
      overview: const [FfiOverviewRow(path: '/r/demo', name: 'demo', pullable: false)],
      repo: repo,
      identity: const FfiIdentity(name: 'Ada', email: 'ada@x'),
      defaultIdentity: const FfiIdentity(name: 'Ada', email: 'ada@x'),
      fetchPrune: true,
      refFilter: const FfiRefFilter(hidden: [], solo: []),
      selection: selection,
      edit: edit,
      diffRequest: diffRequest,
      files: files,
      pulls: pulls,
      actions: actions,
      amend: false,
      rebaseRunning: false,
      forges: const [],
      forgeConnecting: false,
      windowFocused: true,
      watcherOk: true,
      update: update,
    );

class FakeCore implements CoreHandle {
  FakeCore(this.snap, {List<FfiBranch> branches = const []})
      : refList = FfiRefs(branches: branches, tags: const [], stashes: const [], worktrees: const []);
  FfiSnapshot snap;
  FfiRefs refList;
  FfiStatus statusList = const FfiStatus(staged: [], unstaged: []);
  final sent = <FfiCommand>[];

  /// Called on each command (to move the fake state along).
  void Function(FfiCommand)? onSend;
  final _signals = StreamController<CoreSignal>();

  /// What the file browser lists and has open.
  List<String> paths = const [];
  FfiFileView? file;
  List<FfiFileLine> lines = const [];

  void event(FfiEvent e) => _signals.add(CoreSignal.event(e));

  /// The state moves on (with new refs / status when given; their revisions follow `next`'s).
  void change(FfiSnapshot next, {List<FfiBranch>? branches, FfiStatus? status}) {
    snap = next;
    if (branches != null) refList = FfiRefs(branches: branches, tags: const [], stashes: const [], worktrees: const []);
    if (status != null) statusList = status;
    _signals.add(CoreSignal.change(revision: next.revision, graphRev: next.graphRev, diffRev: next.diffRev));
  }

  @override
  FfiSnapshot snapshot() => snap;
  @override
  FfiRefs refs() => refList;
  @override
  FfiStatus status() => statusList;
  @override
  Stream<CoreSignal> signals() => _signals.stream;
  @override
  void send({required FfiCommand command}) {
    sent.add(command);
    onSend?.call(command);
  }
  @override
  Float32List graphMetrics() => Float32List.fromList([28, 14]);
  @override
  Uint32List laneColors() => Uint32List.fromList([0x3B6FE0, 0x38A166]);
  @override
  Future<FfiGraphPage> graphSince({required BigInt knownRev}) async => FfiGraphPage(
        rev: BigInt.one,
        start: 0,
        nodes: [
          for (var r = 0; r < 3; r++)
            FfiGraphNode(
              oid: 'c$r${'0' * 39}',
              summary: 'commit $r',
              author: 0,
              time: 0,
              column: 0,
              row: r,
              parents: [if (r < 2) FfiParentLink(row: r + 1, fromCol: 0, toCol: 0, color: 0)],
              refs: const [],
              isMerge: false,
              isWip: false,
            ),
        ],
        authors: const [FfiAuthor(name: 'Ada', email: 'ada@x')],
        laneCount: 1,
        hasMore: false,
      );
  @override
  Future<FfiDiff?> diff({required FfiDiffLayout layout}) async => null;
  String? edited;
  @override
  String? editText() => edited;
  @override
  Future<List<FfiSpan>> editSpans({required String text}) async =>
      [for (final m in RegExp('final').allMatches(text)) FfiSpan(start: m.start, end: m.end, token: FfiToken.keyword)];
  @override
  Future<FfiChangesUpdate> workspaceChangesSince({required BigInt knownRev}) async =>
      FfiChangesUpdate(rev: knownRev, full: true, repos: const []);
  @override
  Future<List<String>> filesList() async => paths;

  /// What the pull requests view lists and shows.
  List<FfiPullRequest> pulls = const [];
  FfiPullDetail? detail;

  @override
  Future<List<FfiPullRequest>> pullRequests({required bool closed}) async => closed ? const [] : pulls;
  @override
  Future<FfiPullDetail?> pullDetail() async => detail;

  /// What the actions view lists and shows.
  List<FfiWorkflow> workflowList = const [];
  List<FfiWorkflowRun> runList = const [];
  FfiRunDetail? run;

  @override
  Future<List<FfiWorkflow>> workflows() async => workflowList;
  @override
  Future<List<FfiWorkflowRun>> workflowRuns() async => runList;
  @override
  Future<FfiRunDetail?> runDetail() async => run;
  @override
  Future<FfiFileView?> openFile() async => file;
  @override
  Future<List<FfiFileLine>> fileLines({required int start, required int count}) async =>
      lines.skip(start).take(count).toList();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Counts its builds; selects `selector`.
class Probe extends StatelessWidget {
  const Probe(this.selector, this.builds, {super.key});
  final Object? Function(AppModel) selector;
  final List<int> builds;

  @override
  Widget build(BuildContext context) {
    AppScope.select(context, selector);
    builds[0]++;
    return const SizedBox.shrink();
  }
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('AppScope.select rebuilds only when the selected value changes', (tester) async {
    final core = FakeCore(snapshot());
    final model = AppModel(core, UiPrefs.memory());
    final inspector = [0], palette = [0], all = [0];
    await tester.pumpWidget(AppScope(
      model: model,
      child: Column(children: [
        Probe((m) => m.inspectorShown, inspector),
        Probe((m) => (m.paletteOpen, [m.toasts.length]), palette),
        Builder(builder: (context) {
          AppScope.of(context);
          all[0]++;
          return const SizedBox.shrink();
        }),
      ]),
    ));
    await tester.pump();
    final start = (inspector[0], palette[0], all[0]);
    model.toggleInspector();
    await tester.pump();
    expect((inspector[0], palette[0], all[0]), (start.$1 + 1, start.$2, start.$3 + 1));
    model.changed();
    await tester.pump();
    expect((inspector[0], palette[0]), (start.$1 + 1, start.$2));
    model.togglePalette(true);
    await tester.pump();
    expect((inspector[0], palette[0]), (start.$1 + 1, start.$2 + 1));
    model.dispose();
  });

  testWidgets('the window builds on the overview and on a repository', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final core = FakeCore(snapshot());
    final model = AppModel(core, UiPrefs.memory());
    await tester.pumpWidget(SquirkenApp(model: model));
    await settle(tester);
    expect(find.text('demo'), findsWidgets);

    // The repository opens: its graph, refs and changes show.
    core.change(
      snapshot(
        revision: 2,
        repo: const FfiRepoInfo(name: 'demo', path: '/r/demo', headBranch: 'main', detached: false),
        selection: const FfiSelection.workingTree(),
      ),
      branches: const [
        FfiBranch(name: 'main', kind: FfiBranchKind.local, isHead: true, ahead: 0, behind: 0, fullRef: 'refs/heads/main'),
      ],
      status: const FfiStatus(staged: [], unstaged: [FfiStatusEntry(path: 'lib/a.dart', change: FfiChangeKind.modified)]),
    );
    await settle(tester);
    expect(find.text('commit 0'), findsOneWidget);
    expect(find.text('a.dart'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('the file browser opens folded, shows a file and closes when left', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const repo = FfiRepoInfo(name: 'demo', path: '/r/demo', headBranch: 'main', detached: false);
    final core = FakeCore(snapshot(repo: repo))..paths = ['README.md', 'src/main.rs'];
    core.onSend = (c) {
      if (c case FfiCommand_BrowseFiles(:final source?)) {
        core.change(snapshot(revision: 2, repo: repo, files: FfiFileBrowser(source: source), filesRev: 2));
        core.event(const FfiEvent.navigate(view: FfiView.files));
      } else if (c case FfiCommand_OpenFile(:final path)) {
        core.file = FfiFileView(path: path, content: const FfiFileContent.text(lineCount: 1));
        core.lines = const [FfiFileLine(text: 'fn main() {}', spans: [])];
        final files = FfiFileBrowser(source: const FfiTreeSource.workingTree(), openPath: path);
        core.change(snapshot(revision: 3, repo: repo, files: files, filesRev: 2, fileRev: 2));
      }
    };
    final model = AppModel(core, UiPrefs.memory());
    await tester.pumpWidget(SquirkenApp(model: model));
    await settle(tester);

    model.setView(FfiView.files);
    await settle(tester);
    expect(model.view, FfiView.files);
    expect(find.text('README.md'), findsOneWidget);
    expect(find.text('main.rs'), findsNothing);

    await tester.tap(find.text('src'));
    await settle(tester);
    await tester.tap(find.text('main.rs'));
    await settle(tester);
    expect(find.text('fn main() {}', findRichText: true), findsOneWidget);

    model.setView(FfiView.history);
    expect(core.sent.last, const FfiCommand.browseFiles());

    // Another repository: its folders start folded again.
    core.event(const FfiEvent.repoSwitched());
    await settle(tester);
    expect(model.collapsedFileFolders, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('the actions view lists the runs, shows one with its jobs and starts a workflow', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const repo = FfiRepoInfo(name: 'demo', path: '/r/demo', headBranch: 'main', detached: false);
    const pulls = FfiPulls(repo: 'acme/demo', remote: 'origin', closedLoaded: false, loading: false, acting: false);
    FfiActions actions({int? selected}) => FfiActions(
          loading: false,
          acting: false,
          selected: selected,
          rerunAll: true,
          rerunFailed: true,
          cancel: true,
        );
    const run = FfiWorkflowRun(
      id: 12345678901,
      workflow: 'CI',
      key: 'ci.yml',
      title: 'Fix the graph',
      number: '42',
      branch: 'main',
      event: 'push',
      actor: 'grace',
      state: FfiCheckState.failure,
      updated: 0,
      url: 'https://github.com/acme/demo/actions/runs/12345678901',
    );
    const branches = [
      FfiBranch(name: 'origin/main', kind: FfiBranchKind.remote, isHead: false, ahead: 0, behind: 0, fullRef: 'refs/remotes/origin/main'),
    ];
    final core = FakeCore(snapshot(repo: repo, pulls: pulls, actions: actions()), branches: branches)
      ..workflowList = const [
        FfiWorkflow(
          id: '161335',
          name: 'CI',
          key: 'ci.yml',
          dispatchable: true,
          inputs: [FfiWorkflowInput(name: 'target', description: '', kind: FfiInputKind.text(), default_: 'staging', required_: true)],
        ),
      ]
      ..runList = const [run];
    core.onSend = (c) {
      if (c case FfiCommand_SelectRun(:final id?)) {
        core.run = const FfiRunDetail(run: run, jobs: [
          FfiRunJob(
            name: 'test',
            state: FfiCheckState.failure,
            steps: [FfiRunStep(name: 'Run the tests', state: FfiCheckState.failure)],
          ),
        ]);
        core.change(
            snapshot(revision: 2, repo: repo, pulls: pulls, actions: actions(selected: id), runRev: 2));
      }
    };
    final model = AppModel(core, UiPrefs.memory());
    await tester.pumpWidget(SquirkenApp(model: model));
    await settle(tester);

    model.setView(FfiView.actions);
    await settle(tester);
    expect(core.sent.last, const FfiCommand.refreshActions(workflows: true));
    expect(find.text('Fix the graph'), findsOneWidget);

    model.selectRun(run.id);
    await settle(tester);
    // A failed job starts unfolded on its steps.
    expect(find.text('Run the tests'), findsOneWidget);
    await tester.tap(find.text('Re-run failed jobs'));
    expect(core.sent.last, const FfiCommand.rerunRun(id: 12345678901, failedOnly: true));

    model.openSheet(const RunWorkflowSheet());
    await settle(tester);
    await tester.tap(find.text('Run workflow').last);
    await settle(tester);
    expect(
      core.sent.last,
      const FfiCommand.dispatchWorkflow(
          workflow: '161335', reference: 'main', inputs: [FfiInputValue(name: 'target', value: 'staging')]),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('the pull requests view lists them, shows one and leads to its review', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const repo = FfiRepoInfo(name: 'demo', path: '/r/demo', headBranch: 'main', detached: false);
    FfiPulls pulls({int? selected}) => FfiPulls(
          repo: 'acme/demo',
          remote: 'origin',
          closedLoaded: false,
          loading: false,
          acting: false,
          selected: selected,
        );
    const pull = FfiPullRequest(
      number: 7,
      title: 'Add the login page',
      author: 'grace',
      state: FfiPullState.open,
      source: 'feat/login',
      target: 'main',
      updated: 0,
    );
    final core = FakeCore(snapshot(repo: repo, pulls: pulls()))..pulls = const [pull];
    core.onSend = (c) {
      if (c case FfiCommand_SelectPull(:final number?)) {
        core.detail = const FfiPullDetail(
          pull: pull,
          body: 'Adds a login page.',
          checkState: FfiCheckState.success,
          checks: [],
          commits: [FfiPullCommit(oid: 'abcdef1234', summary: 'Login page', author: 'grace', time: 0)],
          files: [],
          reviews: [FfiPullReview(author: 'ada', verdict: FfiReviewVerdict.approve, body: '', time: 0)],
          comments: [],
        );
        core.change(snapshot(revision: 2, repo: repo, pulls: pulls(selected: number), pullRev: 2));
      }
    };
    final model = AppModel(core, UiPrefs.memory());
    await tester.pumpWidget(SquirkenApp(model: model));
    await settle(tester);

    model.setView(FfiView.pullRequests);
    await settle(tester);
    expect(core.sent.last, const FfiCommand.refreshPulls(closed: false));
    expect(find.text('Add the login page'), findsOneWidget);

    model.selectPull(7);
    await settle(tester);
    expect(find.text('Adds a login page.'), findsOneWidget);
    expect(find.text('Checks passed'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);

    await tester.tap(find.text('Review…'));
    await settle(tester);
    expect(model.sheet, isA<ReviewPullSheet>());
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('the update sheet formats the release notes and opens their links', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const notes = '## News\n\n* **Faster** graph, see https://example.com/pull/1';
    final core = FakeCore(snapshot(
      update: const FfiUpdate(
        state: FfiUpdateState.idle(),
        currentVersion: '0.0.3',
        release: FfiRelease(version: '0.0.4', notes: notes),
        canInstall: true,
      ),
    ));
    final model = AppModel(core, UiPrefs.memory());
    await tester.pumpWidget(SquirkenApp(model: model));
    core.event(const FfiEvent.updateAvailable());
    await settle(tester);
    expect(find.text('News', findRichText: true), findsOneWidget);
    expect(find.textContaining('**', findRichText: true), findsNothing);
    await tester.tapOnText(find.textRange.ofSubstring('https://example.com/pull/1'));
    expect(core.sent.last, const FfiCommand.openLink(url: 'https://example.com/pull/1'));
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('"Keep editing" leaves the screen as it was; "Discard" applies the change', (tester) async {
    const request = FfiDiffRequest.unstaged(path: 'a.txt');
    const repo = FfiRepoInfo(name: 'demo', path: '/r/demo', headBranch: 'main', detached: false);
    final core = FakeCore(snapshot(
      repo: repo,
      diffRequest: request,
      edit: const FfiEditSession(path: 'a.txt', dirty: true, saving: false),
    ));
    core.onSend = (c) {
      if (c is FfiCommand_CancelEdit) core.snap = snapshot(revision: 3, repo: repo, diffRequest: request);
    };
    final model = AppModel(core, UiPrefs.memory());
    await tester.pump();
    model.diffFocus = true;

    model.closeDiffFocus();
    expect(model.confirm, isA<DiscardEditsConfirm>());
    expect(model.diffFocus, isTrue);
    model.keepEditing();
    model.openConfirm(null);
    expect(model.diffFocus, isTrue);
    expect(core.sent.whereType<FfiCommand_CancelEdit>(), isEmpty);

    model.closeDiffFocus();
    model.discardEditsAndContinue();
    expect(model.diffFocus, isFalse);
    expect(core.sent.whereType<FfiCommand_CancelEdit>(), isNotEmpty);
    model.dispose();
  });

  testWidgets('the editor colors its text, and again as it is typed', (tester) async {
    final core = FakeCore(snapshot(
      repo: const FfiRepoInfo(name: 'demo', path: '/r/demo', headBranch: 'main', detached: false),
      diffRequest: const FfiDiffRequest.unstaged(path: 'a.dart'),
      edit: const FfiEditSession(path: 'a.dart', dirty: false, saving: false),
    ))
      ..edited = 'final a;';
    final model = AppModel(core, UiPrefs.memory());
    await tester.pumpWidget(MaterialApp(home: AppScope(model: model, child: const Scaffold(body: EditorView()))));
    await tester.pumpAndSettle();

    List<String> colored() {
      final root = tester.state<EditableTextState>(find.byType(EditableText)).renderEditable.text! as TextSpan;
      final out = <String>[];
      root.visitChildren((s) {
        if (s is TextSpan && s.text != null && s.style?.color != null && s != root) out.add(s.text!);
        return true;
      });
      return out;
    }

    expect(colored(), ['final']);
    await tester.enterText(find.byType(TextField), 'final b; final a;');
    await tester.pump();
    expect(colored(), ['final']);
    await tester.pump(SyntaxController.delay);
    await tester.pump();
    expect(colored(), ['final', 'final']);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('a repository open waiting behind "Keep editing" is dropped', (tester) async {
    const repo = FfiRepoInfo(name: 'demo', path: '/r/demo', headBranch: 'main', detached: false);
    final core = FakeCore(snapshot(
      repo: repo,
      diffRequest: const FfiDiffRequest.unstaged(path: 'a.txt'),
      edit: const FfiEditSession(path: 'a.txt', dirty: true, saving: false),
    ));
    final model = AppModel(core, UiPrefs.memory());
    await tester.pump();
    model.openThen('/r/other', const FfiCommand.push());
    expect(model.confirm, isA<DiscardEditsConfirm>());
    model.keepEditing();
    // The other repository opens later by hand: no push follows.
    core.change(snapshot(revision: 5, repo: const FfiRepoInfo(name: 'other', path: '/r/other', detached: false)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(core.sent.whereType<FfiCommand_Push>(), isEmpty);
    model.dispose();
  });

  testWidgets('the rail enters another workspace, ⌘P opens a repository of another workspace in it', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final core = FakeCore(snapshot(workspaces: const [
      FfiWorkspace(name: 'Work', repos: ['/r/demo']),
      FfiWorkspace(name: 'Lab', repos: ['/r/lib']),
    ]));
    final model = AppModel(core, UiPrefs.memory());
    await tester.pumpWidget(SquirkenApp(model: model));
    await settle(tester);

    await tester.tap(find.descendant(of: find.byType(WorkspaceRail), matching: find.text('L')));
    await settle(tester);
    expect(core.sent, contains(const FfiCommand.enterWorkspace(index: 1)));

    core.sent.clear();
    await tester.tap(find.descendant(of: find.byType(WorkspaceRail), matching: find.text('W')));
    await settle(tester);
    expect(core.sent.whereType<FfiCommand_EnterWorkspace>(), isEmpty, reason: 'the active one shows its overview');

    model.toggleRepositoryPalette();
    await settle(tester);
    expect(find.text('Open a repository…'), findsOneWidget);
    await tester.tap(find.text('lib'));
    await settle(tester);
    expect(core.sent, contains(const FfiCommand.enterWorkspace(index: 1, repo: '/r/lib')));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    model.dispose();
  });
}
