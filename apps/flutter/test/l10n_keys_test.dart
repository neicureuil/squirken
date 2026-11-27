// Every `tr('…')` key used by the app has a French entry, in
// lib/l10n/fr_strings.dart or lib/l10n/fr_extra_*.dart — and the area files
// (fr_extra_*.dart) hold no entry that nothing uses any more.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:squirken/l10n/fr_extra.dart';
import 'package:squirken/l10n/fr_strings.dart';
import 'package:squirken/l10n/l10n.dart';
import 'package:squirken/model/ui_types.dart';

/// The string literals of the first argument of every `tr(…)` call in
/// `source`: a plain key, or each branch of `tr(c ? 'a' : 'b')`. Calls whose
/// first argument holds no literal (`tr(key)`) yield nothing.
List<String> trKeys(String source) {
  final keys = <String>[];
  final call = RegExp(r'(?<![\w.$])tr\(');
  for (final m in call.allMatches(source)) {
    var i = m.end;
    var depth = 0;
    while (i < source.length) {
      final c = source[i];
      if (c == "'" || c == '"') {
        final raw = i > 0 && source[i - 1] == 'r';
        final triple = source.startsWith(c * 3, i);
        final quote = triple ? c * 3 : c;
        var j = i + quote.length;
        final buf = StringBuffer();
        var interpolated = false;
        while (j < source.length && !source.startsWith(quote, j)) {
          final ch = source[j];
          if (ch == r'\' && !raw && j + 1 < source.length) {
            final next = source[j + 1];
            buf.write(switch (next) {
              'n' => '\n',
              't' => '\t',
              _ => next,
            });
            j += 2;
            continue;
          }
          if (ch == r'$' && !raw) interpolated = true;
          buf.write(ch);
          j++;
        }
        if (!interpolated) keys.add(buf.toString());
        i = j + quote.length;
        continue;
      }
      if (c == '(' || c == '[' || c == '{') depth++;
      if (c == ')' || c == ']' || c == '}') {
        if (depth == 0) break;
        depth--;
      }
      if (c == ',' && depth == 0) break;
      i++;
    }
  }
  return keys;
}

/// The app's Dart sources (not the generated bindings).
Iterable<File> sources() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart') && !f.path.contains('src/rust') && !f.path.contains('/l10n/fr_'));

/// Keys looked up through a variable (enum labels, a widget's default text).
final dynamicKeys = <String>{
  for (final f in OverviewFilter.values) f.key,
  for (final m in OverviewMode.values) m.key,
  for (final l in DiffLayout.values) l.key,
  for (final t in SettingsTab.values) t.key,
  'Select a file to see its diff',
};

bool translated(String key) => frStrings.containsKey(key) || frExtra.containsKey(key);

void main() {
  test('the key scanner sees plain, double-quoted and ternary keys', () {
    expect(trKeys("tr('A'), tr(\"B\"), tr(x ? 'C' : 'D', [1]), tr(key), xtr('E'), tr('it\\'s')"),
        ['A', 'B', 'C', 'D', "it's"]);
    expect(trKeys(r"tr('%1\$@ on %2\$@', [a, b])"), [r'%1$@ on %2$@']);
  });

  test('every tr() key has a French translation', () {
    final missing = <String>{};
    for (final file in sources()) {
      for (final key in trKeys(file.readAsStringSync())) {
        if (!translated(key)) missing.add('$key  (${file.path})');
      }
    }
    expect(missing, isEmpty, reason: 'Missing French entries:\n${missing.join('\n')}');
  });

  test('every enum label key has a French translation', () {
    final missing = [for (final key in dynamicKeys) if (!translated(key)) key];
    expect(missing, isEmpty, reason: 'Missing French entries:\n${missing.join('\n')}');
  });

  test('the area files hold no unused French entry', () {
    final used = {
      ...dynamicKeys,
      for (final file in sources()) ...trKeys(file.readAsStringSync()),
    };
    final unused = [for (final key in frExtra.keys) if (!used.contains(key)) key];
    expect(unused, isEmpty, reason: 'Unused entries in fr_extra_*.dart:\n${unused.join('\n')}');
  });

  test('tr fills sequential and positional specifiers', () {
    L10n.preference = AppLanguage.en;
    expect(tr('Merge %@ into %@', ['a', 'b']), 'Merge a into b');
    L10n.preference = AppLanguage.fr;
    expect(tr('Merge %@ into %@', ['a', 'b']), 'Merger a dans b');
    L10n.preference = AppLanguage.system;
  });
}
