import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:squirken/bridge.dart';
import 'package:squirken/ui/file_row.dart';

void main() {
  testWidgets('FileRow: the first click acts at once, a second one right after is a double click',
      (tester) async {
    var taps = 0;
    var doubles = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FileRow(
          path: 'lib/main.dart',
          change: FfiChangeKind.modified,
          active: false,
          onTap: () => taps++,
          onDoubleTap: () => doubles++,
        ),
      ),
    ));
    await tester.tap(find.text('main.dart'));
    expect((taps, doubles), (1, 0));
    await tester.tap(find.text('main.dart'));
    expect((taps, doubles), (1, 1));
    // The pair is consumed: a third click starts over.
    await tester.tap(find.text('main.dart'));
    expect((taps, doubles), (2, 1));
  });

  testWidgets('FileRow: a drag carries its payload to a target, a click still clicks', (tester) async {
    var taps = 0;
    Object? dropped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          FileRow(
            path: 'a.txt',
            change: FfiChangeKind.modified,
            active: false,
            onTap: () => taps++,
            drag: 'payload',
          ),
          DragTarget<Object>(
            onAcceptWithDetails: (details) => dropped = details.data,
            builder: (context, _, _) => const SizedBox(height: 80, child: Center(child: Text('target'))),
          ),
        ]),
      ),
    ));
    await tester.tap(find.text('a.txt'));
    expect(taps, 1);

    final gesture = await tester.startGesture(tester.getCenter(find.text('a.txt')), kind: PointerDeviceKind.mouse);
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(find.byType(DragChip), findsOneWidget);
    await gesture.moveTo(tester.getCenter(find.text('target')));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(dropped, 'payload');
    expect(taps, 1);
  });
}
