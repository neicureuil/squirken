import 'package:flutter_test/flutter_test.dart';
import 'package:squirken/model/file_tree.dart';

List<String> names(List<TreeRow<String>> rows) =>
    [for (final r in rows) '${'  ' * r.depth}${r.node.name}${r.node.isFolder ? '/' : ''}'];

void main() {
  test('folders first, sorted, single-child chains merged', () {
    final tree = buildFileTree<String>([
      'README.md',
      'apps/flutter/lib/main.dart',
      'apps/flutter/lib/ui/shell.dart',
      'apps/flutter/pubspec.yaml',
      'Cargo.toml',
      'crates/squirken-frb/src/api.rs',
    ], (p) => p);
    expect(names(flattenTree(tree, {})), [
      'apps/flutter/',
      '  lib/',
      '    ui/',
      '      shell.dart',
      '    main.dart',
      '  pubspec.yaml',
      'crates/squirken-frb/src/',
      '  api.rs',
      'Cargo.toml',
      'README.md',
    ]);
  });

  test('collapsed folders hide their content; files lists every file under a folder', () {
    final tree = buildFileTree<String>(['a/x.txt', 'a/b/y.txt', 'a/b/z.txt', 'c.txt'], (p) => p);
    final rows = flattenTree(tree, {'a/b'});
    expect(names(rows), ['a/', '  b/', '  x.txt', 'c.txt']);
    final a = tree.first;
    expect(a.path, 'a');
    expect(a.files.toList()..sort(), ['a/b/y.txt', 'a/b/z.txt', 'a/x.txt']);
    // A merged folder keeps the deepest path, so collapsing it works.
    final merged = buildFileTree<String>(['p/q/r/f.txt', 'p/q/r/g.txt'], (p) => p);
    expect(merged.single.name, 'p/q/r');
    expect(names(flattenTree(merged, {'p/q/r'})), ['p/q/r/']);
  });

  test('folders that start folded show their content once listed', () {
    final tree = buildFileTree<String>(['a/x.txt', 'a/b/y.txt', 'c.txt'], (p) => p);
    expect(names(flattenTree(tree, {}, startFolded: true)), ['a/', 'c.txt']);
    expect(names(flattenTree(tree, {'a'}, startFolded: true)), ['a/', '  b/', '  x.txt', 'c.txt']);
  });
}
