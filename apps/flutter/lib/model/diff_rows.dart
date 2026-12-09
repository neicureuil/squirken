/// Per-diff derived data, built once per diff rather than on every frame.
library;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../bridge.dart';

/// One row of the unified layout: a hunk header or a line.
sealed class UnifiedRow {
  const UnifiedRow();

  static List<UnifiedRow> flatten(FfiDiff diff) {
    final rows = <UnifiedRow>[];
    for (var i = 0; i < diff.hunks.length; i++) {
      final hunk = diff.hunks[i];
      rows.add(UnifiedHeader(i, hunk.header));
      for (final line in hunk.lines) {
        rows.add(UnifiedLine(line));
      }
    }
    return rows;
  }
}

class UnifiedHeader extends UnifiedRow {
  const UnifiedHeader(this.index, this.text);
  final int index;
  final String text;
}

class UnifiedLine extends UnifiedRow {
  const UnifiedLine(this.line);
  final FfiLine line;
}

/// An image diff's two versions, ready to draw (raster as `MemoryImage`s,
/// which the image cache decodes once; SVG kept as bytes for `flutter_svg`).
class DecodedImages {
  const DecodedImages.empty() : this._(null, null, null);

  const DecodedImages._(this.kind, this.old, this.neu);

  final FfiImageKind? kind;
  final MemoryImage? old;
  final MemoryImage? neu;

  /// The images of `image`: unchanged bytes keep their decoded image, the others leave the image cache.
  DecodedImages next(FfiImageDiff? image) {
    MemoryImage? keep(MemoryImage? held, FfiImageVersion? version) {
      if (held != null && image?.kind == FfiImageKind.raster && version != null && listEquals(held.bytes, version.data)) {
        return held;
      }
      held?.evict();
      return _provider(image?.kind, version);
    }

    return DecodedImages._(image?.kind, keep(old, image?.old), keep(neu, image?.new_));
  }

  /// Drop both images from the image cache.
  void evict() {
    old?.evict();
    neu?.evict();
  }

  static MemoryImage? _provider(FfiImageKind? kind, FfiImageVersion? v) =>
      v == null || kind != FfiImageKind.raster ? null : MemoryImage(v.data);
}

/// Hunk `index` of `diff` as patch text (its header, then each line with its
/// ` ` / `-` / `+` marker), from whichever layout the diff holds — for "Copy
/// hunk" (a selection can't span the rows a lazy list has let go of).
String hunkText(FfiDiff diff, int index) {
  String strip(String s) => s.endsWith('\n') ? s.substring(0, s.length - 1) : s;
  String marker(FfiLineKind kind) => switch (kind) {
        FfiLineKind.added => '+',
        FfiLineKind.removed => '-',
        FfiLineKind.context => ' ',
      };
  final out = <String>[];
  if (diff.hunks.isNotEmpty) {
    if (index < 0 || index >= diff.hunks.length) return '';
    final hunk = diff.hunks[index];
    out.add(strip(hunk.header));
    for (final line in hunk.lines) {
      out.add('${marker(line.kind)}${strip(line.content)}');
    }
    return out.join('\n');
  }
  // Side by side: a changed run pairs removed and added lines row by row;
  // the patch lists the run's removals, then its additions.
  final removed = <String>[], added = <String>[];
  void flush() {
    out
      ..addAll(removed)
      ..addAll(added);
    removed.clear();
    added.clear();
  }

  var inHunk = false;
  for (final row in diff.rows) {
    switch (row) {
      case FfiSideRow_Header(:final hunk, :final text):
        if (inHunk) {
          flush();
          return out.join('\n');
        }
        if (hunk == index) {
          inHunk = true;
          out.add(strip(text));
        }
      case FfiSideRow_Pair(:final left, :final right) when inHunk:
        if (left != null && left.kind == FfiLineKind.context) {
          flush();
          out.add(' ${strip(left.text)}');
        } else {
          if (left != null) removed.add('-${strip(left.text)}');
          if (right != null) added.add('+${strip(right.text)}');
        }
      default:
    }
  }
  flush();
  return out.join('\n');
}
