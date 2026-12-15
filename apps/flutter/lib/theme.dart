/// Colors and small shared widgets. UI code never hardcodes a color: semantic colors come from
/// `Palette`, surfaces and text from the Material `ColorScheme` (light/dark),
/// graph lane colors from the core.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'bridge.dart';
import 'l10n/l10n.dart';

/// The semantic colors the app adds on top of the scheme.
abstract final class Palette {
  static const add = Color.fromRGBO(56, 161, 102, 1);
  static const remove = Color.fromRGBO(214, 69, 82, 1);
  static const modify = Color.fromRGBO(219, 148, 46, 1);
  static const rename = Color.fromRGBO(64, 107, 207, 1);
  static const tag = Color.fromRGBO(204, 140, 26, 1);

  /// Needs attention but isn't an error (changes to commit, diverged…).
  /// Fills and icons; text in this color goes through `warnText`.
  static const warn = Color(0xFFD97706);

  /// `warn` dark enough for text on the light surfaces (≥ 4.5:1).
  static const warnOnLight = Color(0xFFB45309);

  /// Avatar fills, each ≥ 4.5:1 under white initials.
  static const avatars = [
    Color(0xFF3949AB), // indigo
    Color(0xFF2E7D32), // green
    Color(0xFFBF360C), // deep orange
    Color(0xFF8E24AA), // purple
    Color(0xFFC2185B), // pink
    Color(0xFF00796B), // teal
    Color(0xFF1565C0), // blue
  ];
  static final addBg = add.withValues(alpha: 0.13);
  static final removeBg = remove.withValues(alpha: 0.13);

  static Color change(FfiChangeKind kind) => switch (kind) {
        FfiChangeKind.added || FfiChangeKind.untracked => add,
        FfiChangeKind.deleted || FfiChangeKind.conflicted => remove,
        FfiChangeKind.modified || FfiChangeKind.typechange => modify,
        FfiChangeKind.renamed => rename,
      };

  /// Syntax colors, per brightness: each ≥ 4.5:1 on its surface (and on
  /// the diff's added / removed tints).
  static Color token(FfiToken token, BuildContext context) {
    if (token == FfiToken.comment) return secondary(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return dark
        ? switch (token) {
            FfiToken.keyword => const Color(0xFFC586E8),
            FfiToken.string => const Color(0xFF7EC27E),
            FfiToken.number => const Color(0xFF5AB0E6),
            FfiToken.function => const Color(0xFF7AA2F7),
            FfiToken.type => const Color(0xFFE0A55C),
            FfiToken.attribute => const Color(0xFFC9B27A),
            FfiToken.comment => secondary(context),
          }
        : switch (token) {
            FfiToken.keyword => const Color(0xFF8F43B3),
            FfiToken.string => const Color(0xFF2F7A2F),
            FfiToken.number => const Color(0xFF176AA0),
            FfiToken.function => const Color(0xFF3361CC),
            FfiToken.type => const Color(0xFF95590F),
            FfiToken.attribute => const Color(0xFF74602A),
            FfiToken.comment => secondary(context),
          };
  }
}

/// Secondary (dimmed) text.
Color secondary(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;

/// Text in the warn color (a darker amber on the light surfaces).
Color warnText(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? Palette.warn : Palette.warnOnLight;

/// The faintest text (SHAs, dates, folders, line numbers, hints): the
/// scheme's `outline`, kept ≥ 4.5:1 on the surfaces. Hairlines use
/// `separator` (`outlineVariant`) instead.
Color faintText(BuildContext context) => Theme.of(context).colorScheme.outline;

/// Hairlines between areas.
Color separator(BuildContext context) =>
    Theme.of(context).colorScheme.outlineVariant;

/// The accent color.
Color accent(BuildContext context) => Theme.of(context).colorScheme.primary;

/// Row states shared by every list (graph, files, palette, switcher).
/// Kept soft (a hint of the accent) so a selected row doesn't weigh on the
/// list.
Color selectionColor(BuildContext context) => accent(context)
    .withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.14 : 0.07);
Color hoverColor(BuildContext context) =>
    secondary(context).withValues(alpha: 0.08);

/// Durations and curves of every transition (see `ui/motion.dart` for the
/// widgets built on them). Always read a duration through `of` / `hover`, so
/// the system's "reduce motion" setting turns the animations off.
abstract final class Motion {
  /// Small state changes: hover, selection, a tab underline, a chevron.
  static const fast = Duration(milliseconds: 120);

  /// Something entering or leaving: a modal, a toast, a panel, a pushed view.
  static const medium = Duration(milliseconds: 200);

  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;

  static Duration of(BuildContext context, [Duration duration = medium]) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : duration;

  /// Tooltips of whole rows (a path, a hint): slower than a button's, so
  /// they don't pop up while the pointer just crosses a list.
  static const rowTip = Duration(milliseconds: 700);

  /// A row highlight: near-instant when it lights up (the list must feel
  /// immediate under the pointer), eased when it fades.
  static Duration hover(BuildContext context, bool on) =>
      of(context, on ? const Duration(milliseconds: 40) : const Duration(milliseconds: 160));
}

/// `mono`, for code where a parameter of that name shadows it.
TextStyle monoStyle(BuildContext context, {double size = 12, Color? color}) => mono(context, size: size, color: color);

/// A monospaced text style (diffs, SHAs, editor).
TextStyle mono(BuildContext context, {double size = 12, Color? color}) =>
    TextStyle(
      fontFamily: 'Menlo',
      fontFamilyFallback: const ['SF Mono', 'Consolas', 'DejaVu Sans Mono', 'monospace'],
      fontSize: size,
      height: 1.35,
      color: color,
    );

/// The app's Material theme for one brightness.
///
/// Neutral (untinted) surfaces: `surface` is the content (graph, diff),
/// `surfaceContainerLow` the side panels, `surfaceContainerHigh` raised bits
/// (segmented controls, chips), `outlineVariant` the hairlines.
ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF3B6FE0),
    brightness: brightness,
  ).copyWith(
    primary: dark ? const Color(0xFF6E9BFF) : const Color(0xFF3B6FE0),
    onPrimary: Colors.white,
    surface: dark ? const Color(0xFF17181C) : Colors.white,
    onSurface: dark ? const Color(0xFFECECF1) : const Color(0xFF1D1D1F),
    onSurfaceVariant: dark ? const Color(0xFF9B9BA5) : const Color(0xFF6E6E73),
    surfaceContainerLowest: dark ? const Color(0xFF17181C) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF1E1F24) : const Color(0xFFF5F5F7),
    surfaceContainer: dark ? const Color(0xFF222328) : const Color(0xFFF0F0F3),
    surfaceContainerHigh: dark ? const Color(0xFF26272D) : const Color(0xFFEDEDF1),
    surfaceContainerHighest: dark ? const Color(0xFF2E2F36) : const Color(0xFFE6E6EB),
    // Faint text (and control borders): ≥ 4.5:1 on `surface` and
    // `surfaceContainerLow`. Hairlines are `outlineVariant`.
    outline: dark ? const Color(0xFF8A8A94) : const Color(0xFF6F6F74),
    outlineVariant: dark ? const Color(0xFF2C2D34) : const Color(0xFFE5E5EA),
  );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Inter',
    visualDensity: VisualDensity.compact,
    scaffoldBackgroundColor: scheme.surface,
  );
  // One shape for every button, one for every floating surface.
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  return base.copyWith(
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
    scrollbarTheme: const ScrollbarThemeData(thickness: WidgetStatePropertyAll(6)),
    // No ink ripples: every control answers the pointer the way the rows
    // do — a soft highlight that fades in and out.
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    hoverColor: scheme.onSurfaceVariant.withValues(alpha: 0.08),
    // Menus: the modals' card (hairline, soft shadow, untinted), compact.
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? scheme.surfaceContainer : scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: dark ? 0.6 : 0.28),
      menuPadding: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      textStyle: TextStyle(fontFamily: 'Inter', fontSize: 13, color: scheme.onSurface),
    ),
    // Tooltips: small, dark in both themes, close to what they describe.
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 400),
      verticalOffset: 14,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainerHighest : const Color(0xFF2B2C31),
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 11.5, color: Colors.white),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      side: BorderSide(color: scheme.outline, width: 1.3),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: buttonShape)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: buttonShape, side: BorderSide(color: scheme.outlineVariant)),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: buttonShape)),
  );
}

extension FfiChangeKindBadge on FfiChangeKind {
  String get badge => switch (this) {
        FfiChangeKind.added => 'A',
        FfiChangeKind.modified => 'M',
        FfiChangeKind.deleted => 'D',
        FfiChangeKind.renamed => 'R',
        FfiChangeKind.typechange => 'T',
        FfiChangeKind.conflicted => '!',
        FfiChangeKind.untracked => 'U',
      };
}

/// The one-letter change badge used in file lists: the letter in the
/// change's color on a faint square of it.
class ChangeBadge extends StatelessWidget {
  const ChangeBadge(this.kind, {super.key});
  final FfiChangeKind kind;

  @override
  Widget build(BuildContext context) {
    final color = Palette.change(kind);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 17,
      height: 17,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(4.5),
      ),
      child: Text(
        kind.badge,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color, height: 1),
      ),
    );
  }
}

/// A small bordered chip of metadata (a SHA, a parent, a remote), with an
/// icon; tappable when `onTap` is set.
class MetaChip extends StatelessWidget {
  const MetaChip({super.key, required this.icon, required this.text, this.mono = true, this.onTap, this.tooltip});
  final IconData icon;
  final String text;
  final bool mono;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final faint = faintText(context);
    final style = mono
        ? monoStyle(context, size: 11.5, color: secondary(context))
        : TextStyle(fontSize: 11.5, color: secondary(context));
    Widget chip = Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: separator(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 12, color: faint),
            const SizedBox(width: 5),
            Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(height: 1.2))),
          ]),
        ),
      ),
    );
    if (tooltip != null) chip = Tooltip(message: tooltip, child: chip);
    return chip;
  }
}

/// A keyboard shortcut drawn as a key cap ("⌘K").
class KeyHint extends StatelessWidget {
  const KeyHint(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.06) : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: separator(context)),
      ),
      child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: faintText(context), height: 1.2)),
    );
  }
}

/// Additions against deletions as one thin bar, split in proportion.
class DiffStat extends StatelessWidget {
  const DiffStat({super.key, required this.additions, required this.deletions});
  final int additions;
  final int deletions;

  @override
  Widget build(BuildContext context) {
    if (additions + deletions == 0) return const SizedBox(height: 4);
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        height: 4,
        child: Row(children: [
          if (additions > 0) Expanded(flex: additions, child: const ColoredBox(color: Palette.add)),
          if (additions > 0 && deletions > 0) const SizedBox(width: 2),
          if (deletions > 0) Expanded(flex: deletions, child: const ColoredBox(color: Palette.remove)),
        ]),
      ),
    );
  }
}

/// A small colored capsule (ref labels, counts).
class Pill extends StatelessWidget {
  const Pill({super.key, required this.text, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: color),
            ),
          ),
        ]),
      );
}

/// An opaque color from `0xRRGGBB`.
Color rgbColor(int rgb) => Color(0xFF000000 | rgb);

/// A stable hash of a name (FNV-1a over its UTF-8 bytes), to pick a color
/// that stays the same for it and spreads across names.
int nameHash(String name) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode(name)) {
    h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF;
  }
  return h;
}

/// A round avatar with the author's initials.
class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.size = 22});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .split(' ')
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p.characters.first)
        .join()
        .toUpperCase();
    final hash = nameHash(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Palette.avatars[hash % Palette.avatars.length], shape: BoxShape.circle),
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onPrimary,
            height: 1),
      ),
    );
  }
}

/// A section header (sidebar sections, inspector sections, table headers).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: secondary(context)),
      );
}

/// Dates and sizes.
abstract final class Fmt {
  /// "5 min. ago" / "il y a 5 min" (through `tr`, one key per unit and
  /// plural form).
  static String relative(int epochSeconds) {
    final then = DateTime.fromMillisecondsSinceEpoch(epochSeconds * 1000);
    final d = DateTime.now().difference(then);
    if (d.isNegative) return tr('in the future');
    if (d.inSeconds < 60) return tr('%lld sec. ago', [d.inSeconds]);
    if (d.inMinutes < 60) return tr('%lld min. ago', [d.inMinutes]);
    if (d.inHours < 24) return tr('%lld hr. ago', [d.inHours]);
    if (d.inDays < 7) return d.inDays == 1 ? tr('1 day ago') : tr('%lld days ago', [d.inDays]);
    if (d.inDays < 30) return tr('%lld wk. ago', [d.inDays ~/ 7]);
    if (d.inDays < 365) return tr('%lld mo. ago', [d.inDays ~/ 30]);
    final y = d.inDays ~/ 365;
    return y == 1 ? tr('1 yr. ago') : tr('%lld yr. ago', [y]);
  }

  static String absolute(int epochSeconds) {
    final t = DateTime.fromMillisecondsSinceEpoch(epochSeconds * 1000);
    return DateFormat.yMMMd(L10n.localeTag).add_jm().format(t);
  }

  static String bytes(int n) {
    if (n < 1000) return n == 1 ? tr('1 byte') : tr('%lld bytes', [n]);
    var v = n.toDouble();
    var u = 0;
    while (v >= 1000 && u < 3) {
      v /= 1000;
      u++;
    }
    // The decimal separator follows the language (1,5 Mo in French).
    final number = NumberFormat(v >= 100 ? '0' : '0.0', L10n.localeTag).format(v);
    return switch (u) {
      1 => tr('%@ KB', [number]),
      2 => tr('%@ MB', [number]),
      _ => tr('%@ GB', [number]),
    };
  }
}

/// Text with syntax spans (UTF-8 byte ranges of `line`) colored.
TextSpan highlighted(BuildContext context, String line, List<FfiSpan> spans, {Color? base}) {
  final baseStyle = TextStyle(color: base ?? Theme.of(context).colorScheme.onSurface);
  if (spans.isEmpty) return TextSpan(text: line, style: baseStyle);
  // Byte offsets → string (UTF-16) offsets.
  final units = <int>[]; // byte index → utf16 index at that byte
  var u16 = 0;
  for (final rune in line.runes) {
    final bytes = rune < 0x80 ? 1 : rune < 0x800 ? 2 : rune < 0x10000 ? 3 : 4;
    for (var i = 0; i < bytes; i++) {
      units.add(u16);
    }
    u16 += rune >= 0x10000 ? 2 : 1;
  }
  units.add(u16);
  int at(int byte) => units[byte.clamp(0, units.length - 1)];
  return coloredRuns(
    context,
    line,
    [for (final s in spans) FfiSpan(start: at(s.start), end: at(s.end), token: s.token)],
    baseStyle,
  );
}

/// `text` with `runs` (UTF-16 ranges, in order) in their token's color.
TextSpan coloredRuns(BuildContext context, String text, List<FfiSpan> runs, TextStyle? style) {
  final children = <TextSpan>[];
  var cursor = 0;
  for (final run in runs) {
    if (run.start < cursor || run.start >= run.end || run.end > text.length) continue;
    if (run.start > cursor) children.add(TextSpan(text: text.substring(cursor, run.start)));
    children.add(TextSpan(
      text: text.substring(run.start, run.end),
      style: TextStyle(color: Palette.token(run.token, context)),
    ));
    cursor = run.end;
  }
  if (cursor < text.length) children.add(TextSpan(text: text.substring(cursor)));
  return TextSpan(style: style, children: children);
}
