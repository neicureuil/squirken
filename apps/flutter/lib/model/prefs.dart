/// The Flutter app's own visual preferences (theme, language, graph
/// separators and visible columns, panel widths, diff layout) — the macOS
/// app's `@AppStorage`.
/// Domain settings (workspaces, identity, accounts) live in the core's
/// shared settings file instead.
library;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';
import 'ui_types.dart';

class UiPrefs extends ChangeNotifier {
  UiPrefs._(this._store) {
    final s = _store;
    if (s == null) return;
    _theme = ThemeMode.values.asNameMap()[s.getString('theme')] ?? ThemeMode.system;
    _language = AppLanguage.values.asNameMap()[s.getString('language')] ?? AppLanguage.system;
    _graphSeparators = s.getBool('graphSeparators') ?? false;
    _diffLayout = DiffLayout.values.asNameMap()[s.getString('diffLayout')] ?? DiffLayout.sideBySide;
    _fileTree = s.getBool('fileTree') ?? false;
    _deepScan = s.getBool('deepScan') ?? false;
    if (s.getStringList('hiddenGraphColumns') case final hidden?) {
      _hiddenColumns = {for (final name in hidden) ?GraphColumn.values.asNameMap()[name]};
    }
    sidebarWidth = s.getDouble('sidebarWidth') ?? sidebarWidth;
    inspectorWidth = s.getDouble('inspectorWidth') ?? inspectorWidth;
    filesTreeWidth = s.getDouble('filesTreeWidth') ?? filesTreeWidth;
    pullsListWidth = s.getDouble('pullsListWidth') ?? pullsListWidth;
    L10n.preference = _language;
  }

  /// Loads the stored prefs (defaults if the store is unavailable).
  static Future<UiPrefs> load() async {
    try {
      return UiPrefs._(await SharedPreferences.getInstance());
    } catch (_) {
      return UiPrefs._(null);
    }
  }

  /// In-memory prefs (tests).
  factory UiPrefs.memory() => UiPrefs._(null);

  final SharedPreferences? _store;

  ThemeMode _theme = ThemeMode.system;
  AppLanguage _language = AppLanguage.system;
  bool _graphSeparators = false;
  DiffLayout _diffLayout = DiffLayout.sideBySide;
  double sidebarWidth = 250;
  double inspectorWidth = 350;
  double filesTreeWidth = 300;
  double pullsListWidth = 340;

  ThemeMode get theme => _theme;
  set theme(ThemeMode v) {
    _theme = v;
    _store?.setString('theme', v.name);
    notifyListeners();
  }

  /// Applied at once (Flutter rebuilds its text), unlike macOS which relaunches.
  AppLanguage get language => _language;
  set language(AppLanguage v) {
    _language = v;
    L10n.preference = v;
    _store?.setString('language', v.name);
    notifyListeners();
  }

  /// Hairlines between graph rows.
  bool get graphSeparators => _graphSeparators;
  set graphSeparators(bool v) {
    _graphSeparators = v;
    _store?.setBool('graphSeparators', v);
    notifyListeners();
  }

  /// The commit graph's optional columns that are hidden. Stored as the
  /// hidden ones, so a column added later shows by default. Until the user
  /// chooses, the SHA is hidden (the inspector has it).
  Set<GraphColumn> _hiddenColumns = {GraphColumn.sha};

  bool showsColumn(GraphColumn c) => !_hiddenColumns.contains(c);

  void setColumnShown(GraphColumn c, bool shown) {
    if (shown) {
      _hiddenColumns.remove(c);
    } else {
      _hiddenColumns.add(c);
    }
    _store?.setStringList('hiddenGraphColumns', [for (final h in _hiddenColumns) h.name]);
    notifyListeners();
  }

  /// Inspector file lists (staged / changes / a commit's files) as a folder
  /// tree instead of a flat list.
  bool get fileTree => _fileTree;
  bool _fileTree = false;
  set fileTree(bool v) {
    _fileTree = v;
    _store?.setBool('fileTree', v);
    notifyListeners();
  }

  /// "Scan folder for repositories" looks at any depth instead of 3 levels
  /// down.
  bool get deepScan => _deepScan;
  bool _deepScan = false;
  set deepScan(bool v) {
    _deepScan = v;
    _store?.setBool('deepScan', v);
    notifyListeners();
  }

  DiffLayout get diffLayout => _diffLayout;
  set diffLayout(DiffLayout v) {
    _diffLayout = v;
    _store?.setString('diffLayout', v.name);
    notifyListeners();
  }

  /// Persist the column widths (after a drag ends).
  void saveWidths() {
    _store?.setDouble('sidebarWidth', sidebarWidth);
    _store?.setDouble('inspectorWidth', inspectorWidth);
    _store?.setDouble('filesTreeWidth', filesTreeWidth);
    _store?.setDouble('pullsListWidth', pullsListWidth);
  }
}
