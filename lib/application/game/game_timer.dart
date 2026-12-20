import 'dart:async';

/// Receives periodic updates of the accumulated play time.
typedef GameTimerCallback = void Function(Duration elapsed);

/// Injectable play-time source used by `GameController`.
///
/// The controller never reads the wall clock directly, so tests can drive time
/// deterministically and verify pause, resume, restore, and completion.
abstract interface class GameTimer {
  /// Total measured play time.
  Duration get elapsed;

  bool get isRunning;

  /// Starts measuring from [baseElapsed] and reports the accumulated time.
  void start(Duration baseElapsed, GameTimerCallback onElapsed);

  /// Stops measuring and returns the exact accumulated time.
  Duration stop();

  /// Stops measuring and clears the accumulated time.
  void reset();

  void dispose();
}

/// Production timer backed by a [Stopwatch] and a periodic ticker.
final class StopwatchGameTimer implements GameTimer {
  StopwatchGameTimer({this.tickInterval = const Duration(milliseconds: 250)}) {
    if (tickInterval.inMicroseconds <= 0) {
      throw ArgumentError.value(
        tickInterval,
        'tickInterval',
        'The tick interval must be positive.',
      );
    }
  }

  final Duration tickInterval;
  final Stopwatch _stopwatch = Stopwatch();
  Duration _base = Duration.zero;
  Timer? _ticker;
  GameTimerCallback? _onElapsed;
  bool _disposed = false;

  @override
  Duration get elapsed => _base + _stopwatch.elapsed;

  @override
  bool get isRunning => _stopwatch.isRunning;

  @override
  void start(Duration baseElapsed, GameTimerCallback onElapsed) {
    _ensureNotDisposed();
    if (baseElapsed.isNegative) {
      throw ArgumentError.value(
        baseElapsed,
        'baseElapsed',
        'The base elapsed time must not be negative.',
      );
    }

    _ticker?.cancel();
    _stopwatch
      ..stop()
      ..reset();
    _base = baseElapsed;
    _onElapsed = onElapsed;
    _stopwatch.start();
    _ticker = Timer.periodic(tickInterval, (Timer _) {
      if (_disposed || !_stopwatch.isRunning) {
        return;
      }
      _onElapsed?.call(elapsed);
    });
  }

  @override
  Duration stop() {
    final total = elapsed;
    _stopwatch
      ..stop()
      ..reset();
    _base = total;
    _ticker?.cancel();
    _ticker = null;
    _onElapsed = null;
    return total;
  }

  @override
  void reset() {
    stop();
    _base = Duration.zero;
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    stop();
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError('The game timer has been disposed.');
    }
  }
}
