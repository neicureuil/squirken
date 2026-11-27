// Memory / time profile of the Rust → Dart traffic on a big repository, in
// the real app (on an ephemeral core: the user's settings are untouched).
//
//   PERF_REPO=/path/to/big/repo flutter test integration_test/perf_test.dart -d macos
//
// Skipped without PERF_REPO. Prints RSS and timings at each step.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:squirken/bridge.dart';
import 'package:squirken/main.dart';
import 'package:squirken/model/app_model.dart';
import 'package:squirken/model/prefs.dart';

String mb(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final repo = Platform.environment['PERF_REPO'];

  testWidgets('profile a big repository', skip: repo == null, (t) async {
    await RustLib.init();
    await initializeDateFormatting();
    final model = AppModel(CoreHandle.ephemeral(), UiPrefs.memory());
    final boundary = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: boundary, child: SquirkenApp(model: model)));
    final shots = Platform.environment['SHOTS'];
    Future<void> shot(String name) async {
      if (shots == null) return;
      final ro = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final img = await ro.toImage(pixelRatio: 1);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory(shots).createSync(recursive: true);
        File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    Future<void> until(bool Function() done, {int seconds = 60}) async {
      for (var i = 0; i < seconds * 20 && !done(); i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
    }

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
    }

    void report(String step) => debugPrint(
        'PERF $step: rss=${mb(ProcessInfo.currentRss)} maxRss=${mb(ProcessInfo.maxRss)} nodes=${model.graph.nodes.length}');

    await settle();
    report('baseline');

    final open = Stopwatch()..start();
    model.open(repo!);
    await until(() => model.graph.nodes.length > 1);
    open.stop();
    await settle();
    report('opened (${open.elapsedMilliseconds} ms)');
    await shot('perf-opened');

    // snapshot(): pulled on every change.
    final snap = model.snap;
    debugPrint('PERF snapshot payload: branches=${snap.branches.length} tags=${snap.tags.length} '
        'staged=${snap.status.staged.length} unstaged=${snap.status.unstaged.length} overview=${snap.overview.length}');
    final s = Stopwatch()..start();
    for (var i = 0; i < 100; i++) {
      model.core.snapshot();
    }
    s.stop();
    debugPrint('PERF snapshot() (full): ${(s.elapsedMicroseconds / 100 / 1000).toStringAsFixed(2)} ms each');
    // What a pull costs when the long lists didn't move (transfer progress,
    // most watcher events): the light read.
    final l = Stopwatch()..start();
    for (var i = 0; i < 100; i++) {
      model.core.snapshotParts(refs: false, status: false, details: false);
    }
    l.stop();
    debugPrint('PERF snapshotParts() (light): ${(l.elapsedMicroseconds / 100 / 1000).toStringAsFixed(3)} ms each');

    // graph(): one page, then load more pages (each re-sends the whole graph).
    Future<void> timeGraph(String label) async {
      final g = Stopwatch()..start();
      await t.runAsync(() => model.core.graph());
      g.stop();
      debugPrint('PERF graph() $label: ${g.elapsedMilliseconds} ms');
    }

    await timeGraph('${model.graph.nodes.length} nodes');
    for (final target in [10000, 30000]) {
      var pages = 0;
      final loading = Stopwatch()..start();
      while (model.graph.nodes.length < target && model.graph.hasMore) {
        final before = model.graph.nodes.length;
        model.send(const FfiCommand.loadMore());
        await until(() => model.graph.nodes.length > before);
        pages++;
      }
      loading.stop();
      if (pages > 0) {
        debugPrint('PERF load more: $pages pages, ${(loading.elapsedMilliseconds / pages).toStringAsFixed(0)} ms per page '
            '(page = rows sent by graph_since)');
      }
      await settle();
      report('loaded ${model.graph.nodes.length}');
      // RSS right after a burst depends on when the GC last ran: measure
      // again after a few idle seconds.
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
        await t.pump();
      }
      report('idle ${model.graph.nodes.length}');
      // Where the memory is (macOS): malloc zones (Rust, the engine) vs the
      // Dart heap (VM-allocated regions).
      if (Platform.isMacOS) {
        final out = await t.runAsync(() => Process.run('vmmap', ['--summary', '$pid']));
        for (final line in (out?.stdout as String? ?? '').split('\n')) {
          if (RegExp(r'^(MALLOC|DefaultMallocZone|Dart|VM_ALLOCATE|TOTAL|IOAccelerator|IOSurface|__DATA|__TEXT|mapped file)\b').hasMatch(line.trim())) {
            debugPrint('PERF vmmap ${model.graph.nodes.length}: ${line.trim().replaceAll(RegExp(r'\s+'), ' ')}');
          }
        }
      }
      await timeGraph('${model.graph.nodes.length} nodes');
    }
    expect(t.takeException(), isNull);
    model.dispose();
  });
}
