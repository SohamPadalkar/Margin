import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../activity/data/reading_activity.dart';

class ReaderSession {
  ReaderSession(this.activity) {
    _lifecycle = AppLifecycleListener(onStateChange: _lifecycleChanged);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    if (_foreground) _start();
  }

  final ReadingActivityController activity;
  final Stopwatch _clock = Stopwatch();
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _foreground = false;
  bool _disposed = false;
  bool _modalOpen = false;

  void _lifecycleChanged(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && !_modalOpen) {
      _start();
    } else {
      _stop();
    }
  }

  void _start() {
    if (_clock.isRunning) return;
    _clock.start();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _save());
  }

  void _save() {
    final elapsed = _clock.elapsed;
    _clock.reset();
    final end = DateTime.now();
    if (elapsed.inMilliseconds == 0) return;
    unawaited(
      Future.microtask(() => activity.record(end, elapsed)).catchError(
        (Object error, StackTrace stack) => FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stack),
        ),
      ),
    );
  }

  void _stop() {
    _timer?.cancel();
    _clock.stop();
    _save();
  }

  Future<T> whilePaused<T>(Future<T> Function() show) async {
    _modalOpen = true;
    _stop();
    try {
      return await show();
    } finally {
      _modalOpen = false;
      if (_foreground && !_disposed) _start();
    }
  }

  void dispose() {
    _disposed = true;
    _lifecycle.dispose();
    _stop();
  }
}
