import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:squirken/model/prefs.dart';
import 'package:squirken/model/ui_types.dart';

void main() {
  test('graph columns but the SHA show by default, and toggle', () {
    final prefs = UiPrefs.memory();
    expect([for (final c in GraphColumn.values) if (!prefs.showsColumn(c)) c], [GraphColumn.sha]);
    prefs.setColumnShown(GraphColumn.sha, true);
    var notified = 0;
    prefs.addListener(() => notified++);
    prefs.setColumnShown(GraphColumn.author, false);
    expect(prefs.showsColumn(GraphColumn.author), isFalse);
    expect(prefs.showsColumn(GraphColumn.sha), isTrue);
    prefs.setColumnShown(GraphColumn.author, true);
    expect(prefs.showsColumn(GraphColumn.author), isTrue);
    expect(notified, 2);
    expect(GraphColumn.values.every(prefs.showsColumn), isTrue);
  });

  test('hidden graph columns persist; unknown names are ignored', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await UiPrefs.load();
    prefs.setColumnShown(GraphColumn.sha, false);
    final reloaded = await UiPrefs.load();
    expect(reloaded.showsColumn(GraphColumn.sha), isFalse);
    expect(reloaded.showsColumn(GraphColumn.date), isTrue);

    SharedPreferences.setMockInitialValues({
      'flutter.hiddenGraphColumns': ['date', 'gone'],
    });
    final legacy = await UiPrefs.load();
    expect(legacy.showsColumn(GraphColumn.date), isFalse);
    expect(legacy.showsColumn(GraphColumn.author), isTrue);
  });
}
