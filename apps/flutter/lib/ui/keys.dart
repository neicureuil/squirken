/// Keyboard: how a shortcut is written on this platform, and the list keys
/// (↑ ↓ ← → Return Space) that drive the graph and the inspector's files.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../bridge.dart';
import '../model/app_model.dart';

/// A shortcut as the platform writes it: `⇧⌘P` on macOS, `Ctrl+Shift+P`
/// elsewhere.
String shortcutLabel(String key, {bool shift = false, bool alt = false}) => defaultTargetPlatform == TargetPlatform.macOS
    ? '${alt ? '⌥' : ''}${shift ? '⇧' : ''}⌘$key'
    : 'Ctrl+${alt ? 'Alt+' : ''}${shift ? 'Shift+' : ''}$key';

/// Whether a text field holds the focus (app shortcuts that would act on
/// the repository stay out of its way).
bool textFieldFocused() =>
    FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<EditableTextState>() != null;

/// Whether a fetch / pull / push may start: a repository is open, nothing
/// modal is over it and no transfer is running (the shortcuts, the toolbar
/// and the palette share this guard).
bool canStartTransfer(AppModel model) =>
    model.snap.repo != null && model.sheet == null && model.confirm == null && model.snap.transfer == null;

/// Sends the transport `command` unless `canStartTransfer` forbids it.
void startTransfer(AppModel model, FfiCommand command) {
  if (canStartTransfer(model)) model.send(command);
}

/// The unmodified keys of the repo screen. They only act while the lists
/// hold the focus (`AppModel.keyFocus`) — never from a text field, a focused
/// button or under an overlay:
/// ↑ / ↓ move through the graph, or through the inspector's files once →
/// (or a file click, or the diff) put the keys there; ← goes back to the
/// graph; Return opens a commit's first file, or the file under the cursor;
/// Space stages / unstages it.
KeyEventResult handleListKey(AppModel model, KeyEvent event) {
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
  if (!model.keyFocus.hasPrimaryFocus) return KeyEventResult.ignored;
  if (model.sheet != null || model.confirm != null || model.paletteOpen) return KeyEventResult.ignored;
  if (model.view == FfiView.overview ||
      model.view == FfiView.files ||
      model.view == FfiView.pullRequests ||
      model.snap.repo == null ||
      model.snap.edit != null) {
    return KeyEventResult.ignored;
  }
  final keyboard = HardwareKeyboard.instance;
  if (keyboard.isMetaPressed || keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isShiftPressed) {
    return KeyEventResult.ignored;
  }
  final onFiles = model.keysOnFiles;
  final key = event.logicalKey;
  if (key == LogicalKeyboardKey.arrowDown) {
    onFiles ? model.stepFile(1) : model.stepSelection(1);
  } else if (key == LogicalKeyboardKey.arrowUp) {
    onFiles ? model.stepFile(-1) : model.stepSelection(-1);
  } else if (key == LogicalKeyboardKey.arrowRight) {
    model.focusFiles();
  } else if (key == LogicalKeyboardKey.arrowLeft) {
    model.focusGraph();
  } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
    if (event is KeyRepeatEvent) return KeyEventResult.handled;
    model.activate();
  } else if (key == LogicalKeyboardKey.space) {
    if (!onFiles || model.snap.selection is! FfiSelection_WorkingTree) return KeyEventResult.ignored;
    model.toggleStageAtCursor();
  } else {
    return KeyEventResult.ignored;
  }
  return KeyEventResult.handled;
}
