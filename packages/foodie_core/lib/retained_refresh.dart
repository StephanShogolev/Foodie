import 'package:flutter/foundation.dart';

/// Keeps the most recent successful response while an order screen refreshes.
class RetainedRefresh<T extends Object> extends ChangeNotifier {
  RetainedRefresh(this.load);

  final Future<T> Function() load;
  T? value;
  bool failed = false;
  bool _disposed = false;
  bool _again = false;
  Future<void>? _pending;

  /// A call during a refresh loads once more afterwards, because the running
  /// request may have been answered before the latest change.
  Future<void> refresh() {
    if (_disposed) return Future.value();
    if (_pending != null) _again = true;
    return _pending ??= _refresh();
  }

  Future<void> _refresh() async {
    do {
      _again = false;
      try {
        value = await Future<T>.sync(load);
        failed = false;
      } catch (_) {
        failed = true;
      }
      if (!_disposed) notifyListeners();
    } while (_again && !_disposed);
    _pending = null;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
