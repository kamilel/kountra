import 'package:flutter/foundation.dart';

/// The three states of data that has to be fetched.
sealed class LoadState<T> {
  const LoadState();
}

class Loading<T> extends LoadState<T> {
  const Loading();
}

class Loaded<T> extends LoadState<T> {
  const Loaded(this.data);
  final T data;
}

class Failed<T> extends LoadState<T> {
  const Failed(this.error);
  final Object error;
}

/// Loads data for one screen and keeps the result.
///
/// - Loads once when created, then again only when [refreshOn] signals that
///   data changed (e.g. the repository after a new log entry), or when a
///   filter changes and the screen calls [load]. Redraws of the screen do NOT
///   reload or recalculate anything.
/// - While refreshing, the old data stays on screen (no flicker) and
///   [isRefreshing] is true, so a thin progress bar can show it is working.
/// - If an older request finishes after a newer one, its result is ignored.
///
/// The screen that creates it must call [dispose] (releases memory and
/// stops listening).
class AsyncController<T> extends ChangeNotifier {
  AsyncController({required this._fetch, this._refreshOn}) {
    _refreshOn?.addListener(load);
    load();
  }

  final Future<T> Function() _fetch;
  final Listenable? _refreshOn;

  LoadState<T> _state = Loading<T>();
  bool _refreshing = false;
  bool _quiet = false;
  int _requestNumber = 0;
  bool _disposed = false;

  LoadState<T> get state => _state;

  /// True while new data is loading and the old data is still shown.
  bool get isRefreshing => _refreshing;

  /// Whether to show the thin "reloading" line: only for reloads the user
  /// didn't start. A pull-to-refresh already shows its own spinner.
  bool get showsProgressLine => _refreshing && !_quiet;

  /// Reload started by pull-to-refresh (no extra progress line).
  Future<void> refresh() => load(quiet: true);

  Future<void> load({bool quiet = false}) async {
    final request = ++_requestNumber;
    _quiet = quiet;
    if (_state is Loaded<T>) {
      _refreshing = true;
    } else {
      _state = Loading<T>();
    }
    _notify();
    try {
      final data = await _fetch();
      if (_disposed || request != _requestNumber) return;
      _state = Loaded<T>(data);
    } catch (error) {
      if (_disposed || request != _requestNumber) return;
      _state = Failed<T>(error);
    }
    _refreshing = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _refreshOn?.removeListener(load);
    super.dispose();
  }
}
