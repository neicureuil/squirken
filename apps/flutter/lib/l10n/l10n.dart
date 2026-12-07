/// UI text in English or French.
///
/// Keys are the English source strings (format specifiers included: `%@`,
/// `%lld`, `%u`, `%d`, positional `%1$@`), looked up in the French tables:
/// `fr_strings.dart` (shared strings) and `fr_extra_*.dart` (one per UI
/// area). A key missing from both shows in English.
///
/// Never build plurals by gluing suffixes: one key per form.
library;

import 'dart:ui' show PlatformDispatcher;

import 'fr_extra.dart';
import 'fr_strings.dart';

/// The language preference: `system` follows the OS.
enum AppLanguage { system, en, fr }

class L10n {
  L10n._();

  /// Set from `UiPrefs.language`.
  static AppLanguage preference = AppLanguage.system;

  /// Whether text currently shows in French.
  static bool get french => switch (preference) {
        AppLanguage.fr => true,
        AppLanguage.en => false,
        AppLanguage.system =>
          PlatformDispatcher.instance.locale.languageCode == 'fr',
      };

  /// The locale tag for date formatting.
  static String get localeTag => french ? 'fr' : 'en';
}

final _spec = RegExp(r'%(?:(\d+)\$)?(?:@|lld|ld|llu|lu|d|u|i|f)');

/// Translate `key` and fill its format specifiers with `args`, in order (or
/// by position for `%1$@`-style specifiers).
String tr(String key, [List<Object?> args = const []]) {
  final template = L10n.french ? (frStrings[key] ?? frExtra[key] ?? key) : key;
  if (args.isEmpty) return template;
  var next = 0;
  return template.replaceAllMapped(_spec, (m) {
    final pos = m[1];
    final index = pos != null ? int.parse(pos) - 1 : next++;
    return index < args.length ? '${args[index]}' : m[0]!;
  });
}

String repositoryCount(int n) => n == 1 ? tr('1 repository') : tr('%lld repositories', [n]);
