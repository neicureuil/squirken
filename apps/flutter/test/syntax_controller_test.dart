import 'package:flutter_test/flutter_test.dart';
import 'package:squirken/bridge.dart';
import 'package:squirken/ui/syntax_controller.dart';

void main() {
  testWidgets('a text too long to edit smoothly stays plain', (tester) async {
    final read = <int>[];
    final controller = SyntaxController((text) async {
      read.add(text.length);
      return const [];
    });
    controller.open('a' * SyntaxController.maxLength);
    controller.open('a' * (SyntaxController.maxLength + 1));
    await tester.pump(SyntaxController.delay);
    expect(read, [SyntaxController.maxLength]);
    controller.dispose();
  });

  const spans = [
    FfiSpan(start: 0, end: 3, token: FfiToken.keyword),
    FfiSpan(start: 4, end: 7, token: FfiToken.string),
  ];
  List<String> moved(String before, String after) =>
      [for (final s in moveSpans(spans, before, after)) after.substring(s.start, s.end)];

  test('spans follow the text around an edit', () {
    expect(moved('let abc;', '  let abc;'), ['let', 'abc']);
    expect(moved('let abc;', 'let abXc;'), ['let', 'abXc']);
    expect(moved('let abc;', 'let  abc;'), ['let', 'abc']);
    expect(moved('let abc;', 'abc;'), ['abc']);
    expect(moved('let abc;', ''), isEmpty);
  });

  test('an edit never splits a surrogate pair', () {
    // The two emojis share their first half.
    const before = 'a\u{1F600}bc', after = 'a\u{1F601}c';
    final out = moveSpans(const [FfiSpan(start: 0, end: 3, token: FfiToken.string)], before, after);
    expect(out.single.end, 1);
  });
}
