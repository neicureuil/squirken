/// Helpers for what `AppModel` pulls from the core: latest-only loads, revisions to follow.
library;

import '../bridge.dart';

/// Async loads of one thing: a result landing after a newer load started is dropped.
class Latest {
  int _token = 0;

  /// Runs `read`, then `apply` with its result unless another run started meanwhile.
  Future<void> run<T>(Future<T> Function() read, void Function(T) apply) async {
    final token = ++_token;
    final value = await read();
    if (token == _token) apply(value);
  }

  /// Drops the run in flight.
  void cancel() => _token++;

  /// Holds until the next run starts (for follow-up loads of the current one).
  bool Function() get current {
    final token = _token;
    return () => token == _token;
  }
}

/// A revision of the snapshot and what to do when it moves.
class Tracked {
  Tracked(this.revOf, this.load);

  final BigInt Function(FfiSnapshot) revOf;
  final void Function() load;
  BigInt? _held;

  /// Runs `load` when the revision moved since the last sync (always when `force`).
  void sync(FfiSnapshot snap, {bool force = false}) {
    final rev = revOf(snap);
    if (!force && rev == _held) return;
    _held = rev;
    load();
  }
}
