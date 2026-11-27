/// Squirken — the Flutter front end (macOS, Linux, Windows) over the Rust
/// core (`crates/squirken-frb`).
library;

import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'bridge.dart';
import 'l10n/l10n.dart';
import 'model/app_model.dart';
import 'model/prefs.dart';
import 'model/scope.dart';
import 'theme.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  await initializeDateFormatting();
  final prefs = await UiPrefs.load();
  final model = AppModel(CoreHandle(), prefs);
  runApp(SquirkenApp(model: model));
}

class SquirkenApp extends StatefulWidget {
  const SquirkenApp({super.key, required this.model});
  final AppModel model;

  @override
  State<SquirkenApp> createState() => _SquirkenAppState();
}

class _SquirkenAppState extends State<SquirkenApp> with WidgetsBindingObserver {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The OS language matters while the preference follows the system.
    WidgetsBinding.instance.addObserver(this);
    // Window focus: regaining it reloads; losing it pauses polling.
    _lifecycle = AppLifecycleListener(
      onResume: () => widget.model.focusChanged(true),
      onInactive: () => widget.model.focusChanged(false),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => setState(() {});

  @override
  Widget build(BuildContext context) {
    final prefs = widget.model.prefs;
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) => MaterialApp(
        title: 'Squirken',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: prefs.theme,
        locale: switch (prefs.language) {
          AppLanguage.system => null,
          AppLanguage.en => const Locale('en'),
          AppLanguage.fr => const Locale('fr'),
        },
        supportedLocales: const [Locale('en'), Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AppScope(
          model: widget.model,
          // Keyed on the language shown (the preference, or the OS's while it
          // follows the system) so every `tr(…)` re-runs when it changes.
          child: KeyedSubtree(key: ValueKey(L10n.french), child: const RootView()),
        ),
      ),
    );
  }
}
