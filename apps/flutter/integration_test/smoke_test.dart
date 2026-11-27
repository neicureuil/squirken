// Drives the real app (real Rust core, the user's settings) through its main
// screens with read-only actions — nothing is opened, added or written — and
// saves a PNG of each to $SQUIRKEN_SHOTS (if set) for a visual check.
//
//   SQUIRKEN_SHOTS=/tmp/shots flutter test integration_test -d macos
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:squirken/bridge.dart';
import 'package:squirken/l10n/l10n.dart';
import 'package:squirken/main.dart';
import 'package:squirken/model/app_model.dart';
import 'package:squirken/model/prefs.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final shots = Platform.environment['SQUIRKEN_SHOTS'];
  final boundary = GlobalKey();

  Future<void> settle(WidgetTester t, [int ms = 600]) async {
    for (var i = 0; i < ms ~/ 50; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t);
    if (shots == null) return;
    final ro = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await ro.toImage(pixelRatio: 1);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(shots).createSync(recursive: true);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('main screens render against the real core', (t) async {
    await RustLib.init();
    await initializeDateFormatting();
    // In-memory prefs: the test never touches the stored ones.
    final prefs = UiPrefs.memory();
    final model = AppModel(CoreHandle(), prefs);
    await t.pumpWidget(RepaintBoundary(key: boundary, child: SquirkenApp(model: model)));

    // Let the boot auto-open (if any) and the graph load.
    for (var i = 0; i < 60 && (model.snap.repo != null && model.graph.nodes.isEmpty); i++) {
      await settle(t, 100);
    }
    await shot(t, '01-start');
    expect(t.takeException(), isNull);

    if (model.snap.repo != null && model.graph.nodes.isNotEmpty) {
      final commit = model.graph.nodes.firstWhere((n) => !n.isWip, orElse: () => model.graph.nodes.first);
      model.select(commit);
      for (var i = 0; i < 40 && model.snap.commitDetails == null; i++) {
        await settle(t, 100);
      }
      await shot(t, '02-commit');
      final file = model.snap.commitDetails?.files.firstOrNull;
      if (file != null) {
        model.showDiff(FfiDiffRequest.commit(oid: commit.oid, path: file.path));
        for (var i = 0; i < 40 && model.diff == null; i++) {
          await settle(t, 100);
        }
        await shot(t, '03-diff-split');
        model.diffLayout = DiffLayout.inline;
        await shot(t, '04-diff-unified');
        model.diffLayout = DiffLayout.sideBySide;
        model.closeDiffFocus();
      }
      model.setView(FfiView.changes);
      await shot(t, '05-changes');
    }
    model.setView(FfiView.overview);
    await shot(t, '06-overview');
    model.togglePalette(true);
    await shot(t, '07-palette');
    model.togglePalette(false);
    model.openSettings(SettingsTab.appearance);
    await shot(t, '08-settings');
    model.openSheet(const NewBranchSheet());
    await shot(t, '09-new-branch');
    model.openSheet(null);
    prefs.language = AppLanguage.fr;
    prefs.theme = ThemeMode.dark;
    await shot(t, '10-overview-fr-dark');
    if (model.snap.repo != null) {
      model.setView(FfiView.history);
      await shot(t, '11-history-fr-dark');
      prefs.theme = ThemeMode.light;
      model.showChangesTab();
      await settle(t, 1200);
      await shot(t, '12-changes-light');
      prefs.setColumnShown(GraphColumn.author, false);
      prefs.setColumnShown(GraphColumn.sha, false);
      await shot(t, '13-graph-columns');
      prefs.fileTree = true;
      await shot(t, '14-changes-tree');
      final first = model.graph.nodes.where((n) => !n.isWip).firstOrNull;
      if (first != null) model.select(first);
      await settle(t, 1200);
      await shot(t, '15-commit-tree');
    }
    // Every kind of modal, light then dark — shown only, never submitted.
    for (final dark in [false, true]) {
      prefs.theme = dark ? ThemeMode.dark : ThemeMode.light;
      final suffix = dark ? 'dark' : 'light';
      for (final tab in SettingsTab.values) {
        model.openSettings(tab);
        await shot(t, '20-settings-${tab.name}-$suffix');
      }
      model.openSheet(const NewBranchSheet());
      await shot(t, '21-new-branch-$suffix');
      model.openSheet(const CloneSheet());
      await shot(t, '22-clone-$suffix');
      model.openSheet(null);
      model.openConfirm(const DeleteBranchConfirm('feature/demo'));
      await shot(t, '23-confirm-$suffix');
      model.openConfirm(null);
    }
    expect(t.takeException(), isNull);
    model.dispose();
  });
}
