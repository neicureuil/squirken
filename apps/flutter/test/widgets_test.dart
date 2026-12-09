import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:squirken/bridge.dart';
import 'package:squirken/l10n/l10n.dart';
import 'package:squirken/model/diff_rows.dart';
import 'package:squirken/theme.dart';
import 'package:squirken/ui/diff_pane.dart';
import 'package:squirken/ui/overview.dart';
import 'package:squirken/ui/pressable.dart';

FfiDiff diffOf({List<FfiHunk> hunks = const [], List<FfiSideRow> rows = const []}) => FfiDiff(
      path: 'a.txt',
      binary: false,
      additions: 0,
      deletions: 0,
      tooLarge: false,
      hunks: hunks,
      rows: rows,
      empty: false,
    );

FfiCell cell(FfiLineKind kind, String text) => FfiCell(lineno: 1, text: text, kind: kind, spans: const []);

void main() {
  testWidgets('Pressable: focusable, Return and Space activate it, a click too', (tester) async {
    var taps = 0;
    final focus = FocusNode();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Focus(
          focusNode: focus,
          child: Pressable(onTap: () => taps++, label: 'Go', child: const Icon(Icons.add)),
        ),
      ),
    ));
    await tester.tap(find.byType(Pressable));
    expect(taps, 1);
    // Tab moves the focus onto it; the keys activate it.
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(taps, 3);
    expect(tester.getSemantics(find.byType(Pressable)), matchesSemantics(
      label: 'Go',
      isButton: true,
      hasEnabledState: true,
      isEnabled: true,
      isFocusable: true,
      isFocused: true,
      hasTapAction: true,
      hasFocusAction: true,
    ));
    focus.dispose();
  });

  test('homeRelative only shortens a whole leading directory', () {
    expect(homeRelative('/Users/alice/x', '/Users/alice'), '~/x');
    expect(homeRelative('/Users/alice', '/Users/alice/'), '~');
    expect(homeRelative('/Users/alice/x', '/Users/ali'), '/Users/alice/x');
    expect(homeRelative('/opt/x', '/Users/alice'), '/opt/x');
    expect(homeRelative(r'C:\Users\j\x', r'C:\Users\j'), r'~\x');
  });

  test('hunkText rebuilds the patch from either layout', () {
    final unified = diffOf(hunks: [
      const FfiHunk(header: '@@ -1,2 +1,2 @@', lines: [
        FfiLine(kind: FfiLineKind.context, content: 'a\n', spans: []),
        FfiLine(kind: FfiLineKind.removed, content: 'b\n', spans: []),
        FfiLine(kind: FfiLineKind.added, content: 'c\n', spans: []),
      ]),
    ]);
    expect(hunkText(unified, 0), '@@ -1,2 +1,2 @@\n a\n-b\n+c');

    final split = diffOf(rows: [
      const FfiSideRow.header(hunk: 0, text: '@@ -1 +1 @@'),
      FfiSideRow.pair(left: cell(FfiLineKind.removed, 'x'), right: cell(FfiLineKind.added, 'y')),
      FfiSideRow.header(hunk: 1, text: '@@ -9,3 +9,2 @@'),
      FfiSideRow.pair(left: cell(FfiLineKind.context, 'k'), right: cell(FfiLineKind.context, 'k')),
      FfiSideRow.pair(left: cell(FfiLineKind.removed, 'r1'), right: cell(FfiLineKind.added, 'a1')),
      FfiSideRow.pair(left: cell(FfiLineKind.removed, 'r2')),
      FfiSideRow.pair(left: cell(FfiLineKind.context, 'z'), right: cell(FfiLineKind.context, 'z')),
    ]);
    expect(hunkText(split, 0), '@@ -1 +1 @@\n-x\n+y');
    expect(hunkText(split, 1), '@@ -9,3 +9,2 @@\n k\n-r1\n-r2\n+a1\n z');
  });

  test('sizes and relative dates go through tr()', () {
    L10n.preference = AppLanguage.fr;
    expect(Fmt.bytes(1), '1 octet');
    expect(Fmt.bytes(512), '512 octets');
    expect(Fmt.bytes(1500), '1,5 Ko');
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    expect(Fmt.relative(now - 2 * 86400), 'il y a 2 jours');
    expect(Fmt.relative(now + 3600), 'dans le futur');
    L10n.preference = AppLanguage.en;
    expect(Fmt.bytes(1500), '1.5 KB');
    expect(Fmt.relative(now - 86400), '1 day ago');
    L10n.preference = AppLanguage.system;
  });

  testWidgets('CodeLine: copying several lines keeps their line breaks, empty ones too', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    const lines = ['fn main() {', '', '}'];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SelectionArea(
          child: ListView(children: [
            for (final (i, text) in lines.indexed)
              CodeLine(number: i + 1, text: text, spans: const [], kind: FfiLineKind.context, marker: false),
          ]),
        ),
      ),
    ));
    await tester.tapAt(tester.getCenter(find.text('fn main() {')));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pump();
    expect(copied, 'fn main() {\n\n}\n');
  });
}
