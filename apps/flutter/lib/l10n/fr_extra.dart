// French for area-specific UI strings (see l10n.dart). One file per UI
// area so the areas can be edited independently.
import 'fr_extra_actions.dart';
import 'fr_extra_chrome.dart';
import 'fr_extra_files.dart';
import 'fr_extra_inspector.dart';
import 'fr_extra_pulls.dart';
import 'fr_extra_sidebar.dart';

const Map<String, String> frExtra = {
  ...frExtraSidebar,
  ...frExtraInspector,
  ...frExtraChrome,
  ...frExtraFiles,
  ...frExtraPulls,
  ...frExtraActions,
};
