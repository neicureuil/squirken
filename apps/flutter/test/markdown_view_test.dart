// Markdown as forges write it: HTML comments and tags hidden, formatting and links kept.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:squirken/ui/markdown_view.dart';

Future<void> pump(WidgetTester tester, String source, {ValueChanged<String>? onLink}) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: MarkdownView(source, onLink: onLink))));

String shown(WidgetTester tester) =>
    tester.widgetList<RichText>(find.byType(RichText)).map((t) => t.text.toPlainText()).join('\n');

void main() {
  testWidgets('HTML comments and tags are hidden, their text kept', (tester) async {
    await pump(tester, '<!-- bot:v1 -->\n<details>\n<summary><strong>Limit details</strong></summary>\n\nUsed &amp; done<br>today\n</details>');
    final text = shown(tester);
    expect(text, isNot(contains('<')));
    expect(text, contains('Limit details'));
    expect(text, contains('Used & done\ntoday'));
  });

  testWidgets('lists, alerts and code read as such', (tester) async {
    await pump(tester, '> [!WARNING]\n> Review limit reached\n\n- one\n- **two**\n\n`code`');
    final text = shown(tester);
    expect(text, contains('Warning'));
    expect(text, contains('Review limit reached'));
    expect(text, isNot(contains('[!WARNING]')));
    expect(text, contains('•'));
    expect(text, isNot(contains('**')));
    expect(text, isNot(contains('`')));
  });

  testWidgets('a link opens through onLink', (tester) async {
    String? opened;
    await pump(tester, 'See [the docs](https://example.com/docs).', onLink: (url) => opened = url);
    await tester.tapOnText(find.textRange.ofSubstring('the docs'));
    expect(opened, 'https://example.com/docs');
  });
}
