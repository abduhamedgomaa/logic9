import '../../domain/sudoku/difficulty.dart';
import '../../domain/sudoku/generator.dart';

/// Everything one puzzle-generation call needs.
///
/// The request deliberately carries the domain [GenerationConfig] instead of a
/// transport object. The isolate implementation converts it to a sendable DTO.
final class PuzzleGenerationRequest {
  PuzzleGenerationRequest({
    required this.seed,
    required this.config,
    this.watchdogTimeout,
  }) {
    if (watchdogTimeout != null && watchdogTimeout!.inMicroseconds <= 0) {
      throw ArgumentError.value(
        watchdogTimeout,
        'watchdogTimeout',
        'The watchdog timeout must be positive when provided.',
      );
    }
  }

  final int seed;
  final GenerationConfig config;

  /// Hard wall-clock limit for the whole service call, including isolate
  /// creation.
  ///
  /// Null means `config.timeLimit` plus the service grace period. The domain
  /// budget should normally expire first; this watchdog exists for a stuck or
  /// crashed isolate that no longer respects its cooperative budget.
  final Duration? watchdogTimeout;
}

/// A running generation task.
///
/// The task owns the cancellation handle, so callers never need to know about
/// isolate IDs, ports, or transport messages.
abstract interface class PuzzleGenerationTask {
  String get id;

  Future<PuzzleGenerationOutcome> get result;

  /// Requests cancellation.
  ///
  /// Cancellation is idempotent. The isolate implementation kills the worker,
  /// because a cooperative flag cannot interrupt a synchronous search.
  void cancel();
}

sealed class PuzzleGenerationOutcome {
  const PuzzleGenerationOutcome();
}

final class PuzzleGenerationSucceeded extends PuzzleGenerationOutcome {
  const PuzzleGenerationSucceeded({
    required this.puzzle,
    required this.attempts,
    required this.elapsed,
    required this.searchNodes,
  });

  final GeneratedPuzzle puzzle;
  final int attempts;
  final Duration elapsed;
  final int searchNodes;
}

enum PuzzleGenerationFailureReason {
  attemptsExhausted,
  timedOut,
  searchBudgetExhausted,
  watchdogTimeout,
  workerError,
  workerExited,
  invalidResponse,
  serviceDisposed,
}

final class PuzzleGenerationFailed extends PuzzleGenerationOutcome {
  const PuzzleGenerationFailed({
    required this.reason,
    required this.requestedDifficulty,
    required this.seed,
    this.attempts = 0,
    this.elapsed = Duration.zero,
    this.searchNodes = 0,
    this.message,
    this.stackTrace,
  });

  final PuzzleGenerationFailureReason reason;
  final DifficultyLevel requestedDifficulty;
  final int seed;
  final int attempts;
  final Duration elapsed;
  final int searchNodes;

  /// Human-readable diagnostics for service-level failures.
  ///
  /// Domain failures leave this null because their typed reason is enough.
  final String? message;
  final String? stackTrace;
}

final class PuzzleGenerationCanceled extends PuzzleGenerationOutcome {
  const PuzzleGenerationCanceled();
}

abstract interface class PuzzleGenerationService {
  /// Starts a generation task and returns immediately.
  ///
  /// The returned task must be awaited or cancelled. Implementations own all
  /// worker resources and release them when the task settles or the service is
  /// disposed.
  PuzzleGenerationTask start(PuzzleGenerationRequest request);

  /// Cancels every task that is still running and releases the service.
  ///
  /// Disposing is idempotent. Starting a task after disposal is an error.
  Future<void> dispose();
}
