import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:squirken/theme.dart';
import 'package:squirken/ui/motion.dart';

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(body: child),
      ),
    );

void main() {
  Widget presence(String? value, {bool reduceMotion = false}) => _app(
        Presence<String>(
          value: value,
          builder: (context, value, animation) => FadeTransition(opacity: animation, child: Text(value)),
        ),
        reduceMotion: reduceMotion,
      );

  testWidgets('Presence keeps the last value on screen while it leaves', (tester) async {
    await tester.pumpWidget(presence(null));
    expect(find.byType(Text), findsNothing);

    await tester.pumpWidget(presence('sheet'));
    await tester.pumpAndSettle();
    expect(find.text('sheet'), findsOneWidget);

    await tester.pumpWidget(presence(null));
    await tester.pump(Motion.medium ~/ 2);
    expect(find.text('sheet'), findsOneWidget, reason: 'still leaving');
    expect(tester.widget<IgnorePointer>(find.byType(IgnorePointer).last).ignoring, isTrue);

    await tester.pumpAndSettle();
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('Presence is immediate when motion is reduced', (tester) async {
    await tester.pumpWidget(presence('sheet', reduceMotion: true));
    await tester.pumpWidget(presence(null, reduceMotion: true));
    await tester.pump();
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('Collapse builds its rows only while open or closing', (tester) async {
    var builds = 0;
    Widget tree(bool open) => _app(ListView(children: [
          const Text('header'),
          Collapse(
            open: open,
            builder: () {
              builds++;
              return const [Text('a'), Text('b')];
            },
          ),
          const Text('footer'),
        ]));

    await tester.pumpWidget(tree(false));
    expect(builds, 0);
    final closedY = tester.getTopLeft(find.text('footer')).dy;

    await tester.pumpWidget(tree(true));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
    expect(tester.getTopLeft(find.text('footer')).dy, greaterThan(closedY));

    await tester.pumpWidget(tree(false));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsNothing);
    expect(tester.getTopLeft(find.text('footer')).dy, closedY);
  });

  testWidgets('ViewSwitcher fills its box and ends with the new view alone', (tester) async {
    Widget tree(String view) => _app(Column(children: [
          const Text('toolbar'),
          Expanded(
            child: ViewSwitcher(
              slide: (child) => child.key == const ValueKey('diff') ? 0.03 : -0.03,
              child: ColoredBox(key: ValueKey(view), color: Colors.black, child: Text(view)),
            ),
          ),
        ]));

    await tester.pumpWidget(tree('graph'));
    await tester.pumpWidget(tree('diff'));
    await tester.pump(Motion.medium ~/ 2);
    expect(find.text('graph'), findsOneWidget);
    expect(find.text('diff'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('graph'), findsNothing);
    expect(tester.getSize(find.byKey(const ValueKey('diff'))).width, 800);
  });
}
