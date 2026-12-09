part of 'app_model.dart';

/// Outcomes shown bottom-right: success and info expire after 4s, errors stay until dismissed.
mixin _Toasts on _ModelBase {
  final List<Toast> toasts = [];
  int _nextToast = 0;

  /// The 4s expiry of each transient toast, by id.
  final Map<int, Timer> _toastTimers = {};

  void notify(FfiNoticeKind kind, String text) {
    // Re-posting the same message refreshes it instead of stacking a duplicate.
    toasts.removeWhere((t) => t.kind == kind && t.text == text);
    final toast = Toast(id: ++_nextToast, kind: kind, text: text);
    toasts.add(toast);
    if (toasts.length > 4) toasts.removeAt(0);
    for (final gone in _toastTimers.keys.where((id) => !toasts.any((t) => t.id == id)).toList()) {
      _toastTimers.remove(gone)?.cancel();
    }
    if (kind != FfiNoticeKind.error) {
      _toastTimers[toast.id] = Timer(const Duration(seconds: 4), () {
        _toastTimers.remove(toast.id);
        if (_disposed) return;
        toasts.removeWhere((t) => t.id == toast.id);
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void dismissToast(int id) {
    _toastTimers.remove(id)?.cancel();
    toasts.removeWhere((t) => t.id == id);
    notifyListeners();
  }

  @override
  void dispose() {
    for (final t in _toastTimers.values) {
      t.cancel();
    }
    _toastTimers.clear();
    super.dispose();
  }
}
