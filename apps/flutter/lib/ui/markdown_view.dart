/// GitHub-flavored Markdown as text: pull request descriptions and comments, release notes.
library;

import 'package:flutter/gestures.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class MarkdownView extends StatefulWidget {
  const MarkdownView(this.source, {super.key, this.color, this.onLink});
  final String source;
  final Color? color;

  /// A link's URL, when one is clicked.
  final ValueChanged<String>? onLink;

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

class _MarkdownViewState extends State<MarkdownView> {
  late List<md.Node> _nodes = _parse(widget.source);
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void didUpdateWidget(MarkdownView old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source) _nodes = _parse(widget.source);
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  static List<md.Node> _parse(String source) {
    final text = source.replaceAll(_comment, '').replaceAll('\r\n', '\n');
    return md.Document(extensionSet: md.ExtensionSet.gitHubWeb, encodeHtml: false).parse(text);
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final base = TextStyle(fontSize: 12.5, height: 1.45, color: widget.color);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _blocks(context, _nodes, base),
    );
  }

  /// Block nodes, one under the other; inline runs between them become paragraphs.
  List<Widget> _blocks(BuildContext context, List<md.Node> nodes, TextStyle style) {
    final out = <Widget>[];
    final run = <md.Node>[];
    void flush() {
      if (run.isEmpty) return;
      // Raw HTML blocks leave blank lines around what they read as.
      if (run.first case md.Text(:final text)) run.first = md.Text(_plain(text).trimLeft());
      if (run.last case md.Text(:final text)) run.last = md.Text(_plain(text).trimRight());
      final spans = _inline(context, run, style);
      run.clear();
      if (spans.every((s) => s.toPlainText().trim().isEmpty)) return;
      out.add(Text.rich(TextSpan(children: spans), style: style));
    }

    for (final node in nodes) {
      final block = node is md.Element ? _block(context, node, style) : null;
      if (block == null) {
        run.add(node);
        continue;
      }
      flush();
      out.add(block);
    }
    flush();
    return [
      for (final (i, w) in out.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 8), child: w),
    ];
  }

  /// A block element as a widget; null for inline ones.
  Widget? _block(BuildContext context, md.Element e, TextStyle style) {
    final children = e.children ?? const <md.Node>[];
    switch (e.tag) {
      case 'p':
        return Text.rich(TextSpan(children: _inline(context, children, style)), style: style);
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        final size = style.fontSize! + switch (e.tag) { 'h1' => 5, 'h2' => 3.5, 'h3' => 2, _ => 0.5 };
        final heading = style.copyWith(fontSize: size, fontWeight: FontWeight.w600, height: 1.3);
        return Text.rich(TextSpan(children: _inline(context, children, heading)), style: heading);
      case 'ul' || 'ol':
        return _list(context, e, style);
      case 'pre':
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(e.textContent.trimRight(), style: monoStyle(context, size: style.fontSize! - 1)),
        );
      case 'blockquote':
        return _quote(faintText(context), _blocks(context, children, style.copyWith(color: secondary(context))));
      case 'div' when (e.attributes['class'] ?? '').contains('markdown-alert'):
        return _alert(context, e, style);
      case 'hr':
        return const Divider(height: 1);
      case 'table':
        return _table(context, e, style);
      case 'section' || 'div':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _blocks(context, children, style));
      default:
        return null;
    }
  }

  Widget _list(BuildContext context, md.Element list, TextStyle style) {
    final ordered = list.tag == 'ol';
    final start = int.tryParse(list.attributes['start'] ?? '') ?? 1;
    final items = (list.children ?? const <md.Node>[]).whereType<md.Element>().toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, item) in items.indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!_isTask(item))
              SizedBox(
                width: 20,
                child: Text(ordered ? '${start + i}.' : '•', style: style.copyWith(color: faintText(context))),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _blocks(context, item.children ?? const [], style),
              ),
            ),
          ]),
        ),
    ]);
  }

  /// A task list item starts with its checkbox, which replaces the bullet.
  static bool _isTask(md.Element item) => switch (item.children?.firstOrNull) {
        md.Element(tag: 'input') => true,
        _ => false,
      };

  Widget _quote(Color bar, List<Widget> children) => Container(
        padding: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(border: Border(left: BorderSide(color: bar, width: 3))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  /// GitHub's `> [!NOTE]`-style alerts: a colored bar and title.
  Widget _alert(BuildContext context, md.Element e, TextStyle style) {
    final type = (e.attributes['class'] ?? '').split('markdown-alert-').last;
    final color = switch (type) {
      'warning' => Palette.warn,
      'caution' => Palette.remove,
      'important' => Palette.rename,
      'tip' => Palette.add,
      _ => accent(context),
    };
    final children = e.children ?? const <md.Node>[];
    final first = children.firstOrNull;
    final titled = first is md.Element && first.attributes['class'] == 'markdown-alert-title';
    final titleColor = type == 'warning' ? warnText(context) : color;
    return _quote(color, [
      if (titled)
        Text(children.first.textContent.trim(), style: style.copyWith(color: titleColor, fontWeight: FontWeight.w600)),
      ..._blocks(context, titled ? children.skip(1).toList() : children, style),
    ]);
  }

  Widget _table(BuildContext context, md.Element table, TextStyle style) {
    final rows = <List<md.Element>>[];
    void collect(md.Element e) {
      if (e.tag == 'tr') {
        rows.add((e.children ?? const []).whereType<md.Element>().toList());
      } else {
        (e.children ?? const []).whereType<md.Element>().forEach(collect);
      }
    }

    collect(table);
    final grid = Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      border: TableBorder.all(color: separator(context)),
      children: [
        for (final row in rows)
          TableRow(children: [
            for (final cell in row)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text.rich(
                  TextSpan(
                    children: _inline(context, cell.children ?? const [],
                        cell.tag == 'th' ? style.copyWith(fontWeight: FontWeight.w600) : style),
                  ),
                ),
              ),
          ]),
      ],
    );
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: grid);
  }

  List<InlineSpan> _inline(BuildContext context, List<md.Node> nodes, TextStyle style) => [
        for (final node in nodes)
          if (node is md.Element)
            ..._inlineElement(context, node, style)
          else
            TextSpan(text: _plain(node.textContent), style: style),
      ];

  List<InlineSpan> _inlineElement(BuildContext context, md.Element e, TextStyle style) {
    final children = e.children ?? const <md.Node>[];
    switch (e.tag) {
      case 'strong':
        return _inline(context, children, style.copyWith(fontWeight: FontWeight.w600));
      case 'em':
        return _inline(context, children, style.copyWith(fontStyle: FontStyle.italic));
      case 'del':
        return _inline(context, children, style.copyWith(decoration: TextDecoration.lineThrough));
      case 'code':
        final code = monoStyle(context, size: style.fontSize! - 1, color: style.color)
            .copyWith(backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh);
        return [TextSpan(text: e.textContent, style: code)];
      case 'br':
        return const [TextSpan(text: '\n')];
      case 'img':
        final alt = e.attributes['alt'] ?? '';
        return [if (alt.isNotEmpty) TextSpan(text: alt, style: style)];
      case 'input':
        final checked = e.attributes.containsKey('checked');
        return [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 5),
              child: Icon(checked ? Icons.check_box : Icons.check_box_outline_blank,
                  size: style.fontSize! + 2, color: checked ? accent(context) : faintText(context)),
            ),
          ),
        ];
      case 'a':
        final url = e.attributes['href'] ?? '';
        final onLink = widget.onLink;
        final spans = _inline(context, children, style.copyWith(color: accent(context)));
        if (onLink == null || !(url.startsWith('http://') || url.startsWith('https://'))) return spans;
        final recognizer = TapGestureRecognizer()..onTap = () => onLink(url);
        _recognizers.add(recognizer);
        // Taps reach the span under the pointer, so each piece of the link carries the recognizer.
        return [
          for (final span in spans)
            span is TextSpan ? TextSpan(text: span.text, style: span.style, recognizer: recognizer) : span,
        ];
      default:
        return _inline(context, children, style);
    }
  }
}

final _comment = RegExp(r'<!--[\s\S]*?-->');
final _lineBreak = RegExp(r'<br\s*/?>', caseSensitive: false);
final _tag = RegExp(r'</?[a-zA-Z][^>]*>');
final _blankLines = RegExp(r'\n\s*\n+');
// `&amp;` goes last so `&amp;lt;` reads as `&lt;`.
const _entities = {'&lt;': '<', '&gt;': '>', '&quot;': '"', '&#39;': "'", '&nbsp;': ' ', '&amp;': '&'};

/// Raw text with its HTML (tags, a few entities) reduced to what it reads as.
String _plain(String text) {
  var out = text.replaceAll(_lineBreak, '\n').replaceAll(_tag, '');
  _entities.forEach((entity, char) => out = out.replaceAll(entity, char));
  return out.replaceAll(_blankLines, '\n');
}
