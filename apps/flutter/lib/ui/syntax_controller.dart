/// The editor's text controller: colors its text from the core's syntax spans.
library;

import 'dart:async';
import 'dart:math' show min;

import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../model/loads.dart';
import '../theme.dart';

class SyntaxController extends TextEditingController {
  SyntaxController(this._read);

  /// How long typing must pause before the text is highlighted again.
  static const delay = Duration(milliseconds: 120);

  /// Longer texts stay plain: every keystroke lays the whole text out again, run by run.
  static const maxLength = 64 * 1024;

  final Future<List<FfiSpan>> Function(String text) _read;
  final _load = Latest();
  Timer? _timer;

  /// UTF-16 ranges of `text`, in order.
  List<FfiSpan> _spans = const [];

  /// The last span built and what it was built from: moving the caret reuses it.
  TextSpan? _built;
  (String, List<FfiSpan>, TextStyle?, ThemeData)? _builtFrom;

  /// Starts over on another file's text.
  void open(String text) {
    _spans = const [];
    this.text = text;
    _highlight();
  }

  @override
  set value(TextEditingValue next) {
    if (next.text != text) {
      // Until the new spans come, the current ones follow the edit.
      _spans = moveSpans(_spans, text, next.text);
      _load.cancel();
      _timer?.cancel();
      _timer = Timer(delay, _highlight);
    }
    super.value = next;
  }

  void _highlight() {
    _timer?.cancel();
    if (text.isEmpty) return;
    if (text.length > maxLength) {
      _spans = const [];
      notifyListeners();
      return;
    }
    _load.run(() => _read(text), (spans) {
      _spans = spans;
      notifyListeners();
    });
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    if (_spans.isEmpty) {
      return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    }
    final from = (text, _spans, style, Theme.of(context));
    if (_builtFrom != from) {
      _built = coloredRuns(context, text, _spans, style);
      _builtFrom = from;
    }
    return _built!;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _load.cancel();
    super.dispose();
  }
}

/// `spans` of `before` moved to where they are in `after`, which differs by one edit.
List<FfiSpan> moveSpans(List<FfiSpan> spans, String before, String after) {
  if (spans.isEmpty) return spans;
  final shortest = min(before.length, after.length);
  var start = 0;
  while (start < shortest && before.codeUnitAt(start) == after.codeUnitAt(start)) {
    start++;
  }
  // Never between the two halves of a surrogate pair: such a run can't be drawn.
  if (start > 0 && before.codeUnitAt(start - 1) & 0xFC00 == 0xD800) start--;
  var end = before.length;
  final grown = after.length - before.length;
  while (end > start && end + grown > start && before.codeUnitAt(end - 1) == after.codeUnitAt(end + grown - 1)) {
    end--;
  }
  if (end < before.length && before.codeUnitAt(end) & 0xFC00 == 0xDC00) end++;
  int move(int at, int inside) => at < start ? at : at >= end ? at + grown : inside;
  final moved = [
    // Inside the replaced text, a start goes after it and an end before it.
    for (final s in spans) FfiSpan(start: move(s.start, end + grown), end: move(s.end, start), token: s.token),
  ];
  return moved.where((s) => s.start < s.end).toList();
}
