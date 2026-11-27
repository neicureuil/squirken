/// Makes the `AppModel` available to every widget below it.
///
/// - `AppScope.of(context)`: the model, rebuilding `context` on every change
///   (simple widgets, modals).
/// - `AppScope.select(context, (m) => …)`: one value of it, rebuilding
///   `context` only when that value changes (`==`, lists / sets / maps and
///   records of them compared by content) — for the widgets on screen all
///   the time (graph rows, inspector, sidebar, toolbar).
/// - `AppScope.read(context)`: the model without subscribing (handlers).
///
/// A widget may call `select` several times; it rebuilds when any of the
/// values moves. It must not mix in reads of other model fields during
/// build through `read` (they wouldn't be tracked).
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app_model.dart';

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.model, required super.child});

  final AppModel model;

  /// The model, subscribing `context` to all of its changes.
  static AppModel of(BuildContext context) {
    final element = _element(context);
    context.dependOnInheritedElement(element);
    return element.model;
  }

  /// What `selector` picks from the model, subscribing `context` to changes
  /// of that value only.
  static T select<T>(BuildContext context, T Function(AppModel model) selector) {
    final element = _element(context);
    final value = selector(element.model);
    context.dependOnInheritedElement(element, aspect: _Selection<T>(selector, value));
    return value;
  }

  /// The model without subscribing (event handlers).
  static AppModel read(BuildContext context) => _element(context).model;

  static _AppScopeElement _element(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<AppScope>();
    assert(element != null, 'No AppScope above this widget');
    return element! as _AppScopeElement;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.model != model;

  @override
  InheritedElement createElement() => _AppScopeElement(this);
}

/// One `select` call: the selector and the value it gave at build time.
class _Selection<T> {
  _Selection(this.selector, this.value);
  final T Function(AppModel) selector;
  final T value;

  bool changed(AppModel model) => !_same(selector(model), value);
}

/// A dependent's subscription: everything (`of`), or its selections. They
/// are collected anew on each build of the dependent: the first selection
/// registered after the dependent's last build clears the old ones.
class _Dependency {
  bool all = false;
  final List<_Selection<Object?>> selections = [];
  bool stale = false;
  bool pending = false;
}

class _AppScopeElement extends InheritedElement {
  _AppScopeElement(AppScope super.widget) {
    model.addListener(_changed);
  }

  AppModel get model => (widget as AppScope).model;
  bool _dirty = false;

  /// Dependencies registered since the last microtask: marked stale then,
  /// so their dependent's next build starts a fresh list (one microtask for
  /// all of them).
  final List<_Dependency> _registering = [];

  @override
  void update(AppScope newWidget) {
    final old = model;
    if (old != newWidget.model) {
      old.removeListener(_changed);
      newWidget.model.addListener(_changed);
    }
    super.update(newWidget);
  }

  void _changed() {
    _dirty = true;
    markNeedsBuild();
  }

  @override
  Widget build() {
    if (_dirty) {
      _dirty = false;
      notifyClients(widget as AppScope);
    }
    return super.build();
  }

  @override
  void unmount() {
    model.removeListener(_changed);
    super.unmount();
  }

  @override
  void updateDependencies(Element dependent, Object? aspect) {
    var dep = getDependencies(dependent) as _Dependency?;
    if (dep == null) {
      dep = _Dependency();
      setDependencies(dependent, dep);
    }
    if (dep.stale) {
      dep
        ..stale = false
        ..all = false
        ..selections.clear();
    }
    if (aspect is _Selection) {
      dep.selections.add(aspect as _Selection<Object?>);
    } else {
      dep.all = true;
    }
    // Everything registered in this build counts; the next build starts over.
    if (!dep.pending) {
      dep.pending = true;
      if (_registering.isEmpty) scheduleMicrotask(_markStale);
      _registering.add(dep);
    }
  }

  void _markStale() {
    for (final d in _registering) {
      d
        ..pending = false
        ..stale = true;
    }
    _registering.clear();
  }

  @override
  void notifyDependent(AppScope oldWidget, Element dependent) {
    final dep = getDependencies(dependent) as _Dependency?;
    if (dep == null || dependent.dirty) return;
    if (oldWidget.model != model || dep.all || dep.selections.any((s) => s.changed(model))) {
      dependent.didChangeDependencies();
    }
  }
}

/// Equality for selected values: `==`, with lists, sets, maps and records
/// compared by content (one level of records, nested collections deep).
bool _same(Object? a, Object? b) {
  if (identical(a, b) || a == b) return true;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_same(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Set && b is Set) return a.length == b.length && a.containsAll(b);
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k) || !_same(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is Record && b is Record) return _sameRecord(a, b);
  return false;
}

/// Records holding lists aren't `==` by content: compare their fields
/// (positional records up to 8 fields; others fall back to `==`).
bool _sameRecord(Record a, Record b) {
  final fa = _fields(a), fb = _fields(b);
  if (fa == null || fb == null || fa.length != fb.length) return false;
  for (var i = 0; i < fa.length; i++) {
    if (!_same(fa[i], fb[i])) return false;
  }
  return true;
}

List<Object?>? _fields(Record r) => switch (r) {
      (final Object? a, final Object? b) => [a, b],
      (final Object? a, final Object? b, final Object? c) => [a, b, c],
      (final Object? a, final Object? b, final Object? c, final Object? d) => [a, b, c, d],
      (final Object? a, final Object? b, final Object? c, final Object? d, final Object? e) => [a, b, c, d, e],
      (final Object? a, final Object? b, final Object? c, final Object? d, final Object? e, final Object? f) => [
          a, b, c, d, e, f
        ],
      (
        final Object? a,
        final Object? b,
        final Object? c,
        final Object? d,
        final Object? e,
        final Object? f,
        final Object? g
      ) =>
        [a, b, c, d, e, f, g],
      (
        final Object? a,
        final Object? b,
        final Object? c,
        final Object? d,
        final Object? e,
        final Object? f,
        final Object? g,
        final Object? h
      ) =>
        [a, b, c, d, e, f, g, h],
      _ => null,
    };
