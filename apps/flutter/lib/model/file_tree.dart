/// File lists as a folder tree (the inspector's "tree view"): folders first,
/// then files, each level sorted by name; a folder whose only content is one
/// sub-folder is merged with it (`apps/flutter/lib`), so deep paths don't
/// cost one row per level. Pure data — the widgets live in `ui/file_tree_view`.
library;

/// A folder of the tree, or a file (`item` set).
class TreeNode<T> {
  TreeNode.folder(this.name, this.path) : item = null;
  TreeNode.file(this.name, this.path, T this.item);

  /// What the row shows: a file name, or one or more merged folder names.
  final String name;

  /// The full path (a folder's has no trailing slash).
  final String path;
  final T? item;
  final List<TreeNode<T>> children = [];

  bool get isFolder => item == null;

  /// Every file under this node (itself, for a file).
  Iterable<T> get files sync* {
    if (item != null) {
      yield item as T;
      return;
    }
    for (final c in children) {
      yield* c.files;
    }
  }
}

/// A row of the flattened tree: a node and how deep it sits.
typedef TreeRow<T> = ({TreeNode<T> node, int depth});

/// The tree of `items`, by their `/`-separated `pathOf`.
List<TreeNode<T>> buildFileTree<T>(Iterable<T> items, String Function(T) pathOf) {
  final root = TreeNode<T>.folder('', '');
  for (final item in items) {
    final parts = pathOf(item).split('/');
    var node = root;
    for (var i = 0; i < parts.length - 1; i++) {
      final path = parts.sublist(0, i + 1).join('/');
      var next = node.children.where((c) => c.isFolder && c.path == path).firstOrNull;
      if (next == null) {
        next = TreeNode<T>.folder(parts[i], path);
        node.children.add(next);
      }
      node = next;
    }
    node.children.add(TreeNode<T>.file(parts.last, pathOf(item), item));
  }
  return [for (final c in _sorted(root.children)) _compact(c)];
}

/// Merges a folder with its only child folder, recursively, and sorts.
TreeNode<T> _compact<T>(TreeNode<T> node) {
  if (!node.isFolder) return node;
  var merged = node;
  while (merged.children.length == 1 && merged.children.first.isFolder) {
    final only = merged.children.first;
    final joined = TreeNode<T>.folder('${merged.name}/${only.name}', only.path);
    joined.children.addAll(only.children);
    merged = joined;
  }
  final out = TreeNode<T>.folder(merged.name, merged.path);
  out.children.addAll([for (final c in _sorted(merged.children)) _compact(c)]);
  return out;
}

List<TreeNode<T>> _sorted<T>(List<TreeNode<T>> nodes) => [...nodes]
  ..sort((a, b) {
    if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });

/// The visible rows, depth-first, skipping folders in `collapsed` (when `startFolded`: those not in it).
List<TreeRow<T>> flattenTree<T>(List<TreeNode<T>> roots, Set<String> collapsed, {bool startFolded = false}) {
  final out = <TreeRow<T>>[];
  void walk(TreeNode<T> node, int depth) {
    out.add((node: node, depth: depth));
    if (node.isFolder && collapsed.contains(node.path) == startFolded) {
      for (final c in node.children) {
        walk(c, depth + 1);
      }
    }
  }

  for (final r in roots) {
    walk(r, 0);
  }
  return out;
}
