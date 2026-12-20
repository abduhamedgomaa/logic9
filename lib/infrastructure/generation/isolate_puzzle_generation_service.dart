import 'dart:async';
import 'dart:isolate';

import '../../application/generation/puzzle_generation_service.dart';
import '../../domain/sudoku/difficulty.dart';
import '../../domain/sudoku/generator.dart';
import 'generation_messages.dart';

/// The function that runs inside a worker isolate.
///
/// It is injectable so tests can exercise worker crashes, unexpected exits,
/// malformed responses, and watchdog kills without depending on generator
/// timing.
typedef PuzzleGenerationIsolateEntrypoint =
    void Function(GenerationSpawnMessage message);

/// Default worker entry point.
///
/// The final response is sent through [Isolate.exit] on the same port that
/// receives uncaught errors and the exit notification. That port therefore
/// carries one ordered lifecycle stream: a result sent before termination is
/// always delivered before the final `null` exit notification. This is the
/// same pattern the Dart SDK uses in `Isolate.run`.
void puzzleGenerationIsolateMain(GenerationSpawnMessage message) {
  final response = _runGeneration(message.request);
  Isolate.exit(message.replyPort, response);
}

GenerationResponseDto _runGeneration(GenerationRequestDto request) {
  try {
    final result = SudokuGenerator().generate(
      seed: request.seed,
      config: request.toConfig(),
    );
    return switch (result) {
      GenerationSuccess() => GenerationSuccessDto.fromDomain(result),
      GenerationFailure() => GenerationFailureDto.fromDomain(result),
    };
  } catch (error, stackTrace) {
    return GenerationErrorDto(
      error: error.toString(),
      stackTrace: stackTrace.toString(),
    );
  }
}

/// Isolate-backed [PuzzleGenerationService].
///
/// One worker isolate is created per task. Cancellation, watchdog expiry, and
/// disposal all kill that isolate immediately; a cooperative cancel message
/// cannot interrupt a synchronous search.
///
/// Each task owns a single lifecycle port. The worker result, uncaught errors,
/// and the isolate exit notification all arrive on that port in send order, so
/// success never depends on a timer winning a race against `onExit`.
final class IsolatePuzzleGenerationService implements PuzzleGenerationService {
  IsolatePuzzleGenerationService({
    this.watchdogGrace = const Duration(seconds: 5),
    this.entrypoint = puzzleGenerationIsolateMain,
  }) {
    if (watchdogGrace.inMicroseconds <= 0) {
      throw ArgumentError.value(
        watchdogGrace,
        'watchdogGrace',
        'The watchdog grace period must be positive.',
      );
    }
  }

  /// Extra wall-clock time granted after the domain time limit.
  final Duration watchdogGrace;

  /// Worker entry point. Tests inject alternatives here.
  final PuzzleGenerationIsolateEntrypoint entrypoint;
  final Map<String, _ActiveGeneration> _active = <String, _ActiveGeneration>{};
  Future<void>? _disposeFuture;
  var _nextId = 0;
  var _disposed = false;

  /// Number of tasks whose ports have not been released yet.
  ///
  /// Exposed for diagnostics and tests; callers should normally await the task
  /// result instead.
  int get activeRequestCount => _active.length;

  bool get isDisposed => _disposed;

  @override
  PuzzleGenerationTask start(PuzzleGenerationRequest request) {
    if (_disposed) {
      throw StateError('The puzzle generation service has been disposed.');
    }

    final id = 'generation-${_nextId++}';
    final active = _ActiveGeneration(
      id: id,
      request: request,
      completer: Completer<PuzzleGenerationOutcome>(),
    );
    _active[id] = active;
    unawaited(_spawn(active));

    return _IsolateGenerationTask(
      id,
      active.completer.future,
      () => _cancel(active),
    );
  }

  Future<void> _spawn(_ActiveGeneration active) async {
    try {
      final port = RawReceivePort();
      active.port = port;
      port.handler = (Object? message) {
        _onMessage(active, message);
      };
      active.watchdog = Timer(_watchdogDuration(active.request), () {
        _onWatchdog(active);
      });

      final isolate = await Isolate.spawn<GenerationSpawnMessage>(
        entrypoint,
        GenerationSpawnMessage(
          replyPort: port.sendPort,
          request: GenerationRequestDto.fromRequest(active.request),
        ),
        // The result, uncaught errors, and the exit notification all use this
        // one port. Messages from one isolate to one port are delivered in
        // order, so a result sent by `Isolate.exit` is handled before the final
        // `null` exit notification. This is the same pattern as `Isolate.run`.
        onError: port.sendPort,
        onExit: port.sendPort,
        errorsAreFatal: true,
        debugName: active.id,
      );
      active.isolate = isolate;
      active.spawnCompleted = true;

      if (active.settled) {
        isolate.kill(priority: Isolate.immediate);
        _release(active);
      }
    } catch (error, stackTrace) {
      // This also covers failures before `Isolate.spawn` starts, such as a
      // port that cannot be created or a worker argument that cannot be sent.
      active.spawnCompleted = true;
      if (active.settled) {
        _release(active);
        return;
      }
      _settle(
        active,
        _failureFor(
          active,
          PuzzleGenerationFailureReason.workerError,
          message: 'Failed to start the generation isolate: $error',
          stackTrace: stackTrace.toString(),
        ),
      );
    }
  }

  void _cancel(_ActiveGeneration active) {
    if (active.settled) {
      return;
    }
    _settle(active, const PuzzleGenerationCanceled());
  }

  void _onMessage(_ActiveGeneration active, Object? message) {
    if (active.settled) {
      // The task is already settled. Do not release here: if the spawn future
      // has not completed yet, releasing early would let `dispose()` return
      // before the isolate is killed. The spawn completion path releases.
      return;
    }

    if (message == null) {
      // The worker terminated without sending a result. Any result sent before
      // termination was delivered earlier on this same port.
      _settle(
        active,
        _failureFor(
          active,
          PuzzleGenerationFailureReason.workerExited,
          message: 'The generation isolate exited without a result.',
        ),
      );
      return;
    }

    if (message is List<Object?>) {
      // Uncaught worker error delivered by `Isolate.spawn`'s `onError` handler.
      // The VM sends `[error, stackTrace]`.
      final error = message.isNotEmpty ? message.first.toString() : null;
      final stackTrace = message.length > 1 ? message[1].toString() : null;
      _settle(
        active,
        _failureFor(
          active,
          PuzzleGenerationFailureReason.workerError,
          message: error ?? 'The generation isolate failed.',
          stackTrace: stackTrace,
        ),
      );
      return;
    }

    if (message is! GenerationResponseDto) {
      _settle(
        active,
        _failureFor(
          active,
          PuzzleGenerationFailureReason.invalidResponse,
          message: 'The worker returned an unknown response type.',
        ),
      );
      return;
    }

    switch (message) {
      case GenerationSuccessDto():
        _handleSuccess(active, message);
      case GenerationFailureDto():
        _handleFailure(active, message);
      case GenerationErrorDto():
        _settle(
          active,
          _failureFor(
            active,
            PuzzleGenerationFailureReason.workerError,
            message: message.error,
            stackTrace: message.stackTrace,
          ),
        );
    }
  }

  void _handleSuccess(_ActiveGeneration active, GenerationSuccessDto response) {
    try {
      if (response.attempts < 0 ||
          response.elapsedMicroseconds < 0 ||
          response.searchNodes < 0) {
        throw const FormatException('The worker returned negative metrics.');
      }
      final puzzle = response.puzzle.toDomain();
      if (puzzle.seed != active.request.seed ||
          puzzle.difficulty != active.request.config.difficulty) {
        throw const FormatException(
          'The worker returned a puzzle for a different request.',
        );
      }

      _settle(
        active,
        PuzzleGenerationSucceeded(
          puzzle: puzzle,
          attempts: response.attempts,
          elapsed: Duration(microseconds: response.elapsedMicroseconds),
          searchNodes: response.searchNodes,
        ),
      );
    } catch (error, stackTrace) {
      _settle(
        active,
        _failureFor(
          active,
          PuzzleGenerationFailureReason.invalidResponse,
          message: 'The worker returned an invalid success response: $error',
          stackTrace: stackTrace.toString(),
        ),
      );
    }
  }

  void _handleFailure(_ActiveGeneration active, GenerationFailureDto response) {
    final reason = _parseDomainFailureReason(response.reason);
    final difficulty = _difficultyByName(response.requestedDifficulty);
    if (reason == null ||
        difficulty == null ||
        response.seed != active.request.seed ||
        difficulty != active.request.config.difficulty ||
        response.attempts < 0 ||
        response.elapsedMicroseconds < 0 ||
        response.searchNodes < 0) {
      _settle(
        active,
        _failureFor(
          active,
          PuzzleGenerationFailureReason.invalidResponse,
          message: 'The worker returned an invalid failure response.',
        ),
      );
      return;
    }

    _settle(
      active,
      PuzzleGenerationFailed(
        reason: reason,
        requestedDifficulty: difficulty,
        seed: response.seed,
        attempts: response.attempts,
        elapsed: Duration(microseconds: response.elapsedMicroseconds),
        searchNodes: response.searchNodes,
      ),
    );
  }

  void _onWatchdog(_ActiveGeneration active) {
    if (active.settled) {
      return;
    }
    final timeout = _watchdogDuration(active.request);
    _settle(
      active,
      _failureFor(
        active,
        PuzzleGenerationFailureReason.watchdogTimeout,
        message:
            'The generation isolate did not finish within '
            '${timeout.inMilliseconds} ms.',
      ),
    );
  }

  Duration _watchdogDuration(PuzzleGenerationRequest request) {
    return request.watchdogTimeout ?? request.config.timeLimit + watchdogGrace;
  }

  PuzzleGenerationFailed _failureFor(
    _ActiveGeneration active,
    PuzzleGenerationFailureReason reason, {
    int attempts = 0,
    Duration elapsed = Duration.zero,
    int searchNodes = 0,
    String? message,
    String? stackTrace,
  }) {
    return PuzzleGenerationFailed(
      reason: reason,
      requestedDifficulty: active.request.config.difficulty,
      seed: active.request.seed,
      attempts: attempts,
      elapsed: elapsed,
      searchNodes: searchNodes,
      message: message,
      stackTrace: stackTrace,
    );
  }

  void _settle(_ActiveGeneration active, PuzzleGenerationOutcome outcome) {
    if (active.settled) {
      return;
    }

    // Set the flag synchronously before completing the future. This is the
    // single settle point, so no late lifecycle message can settle twice.
    active.settled = true;
    active.watchdog?.cancel();
    // Always kill. A worker that already sent a result may still be alive, and
    // a settled task must never leave an isolate running.
    active.isolate?.kill(priority: Isolate.immediate);
    if (!active.completer.isCompleted) {
      active.completer.complete(outcome);
    }
    if (active.spawnCompleted) {
      _release(active);
    }
  }

  void _release(_ActiveGeneration active) {
    if (active.released) {
      return;
    }
    active.released = true;
    _active.remove(active.id);
    active.watchdog?.cancel();
    active.port?.close();

    if (!active.cleaned.isCompleted) {
      active.cleaned.complete();
    }
  }

  @override
  Future<void> dispose() {
    return _disposeFuture ??= _dispose();
  }

  Future<void> _dispose() async {
    _disposed = true;

    final active = _active.values.toList(growable: false);
    for (final item in active) {
      if (!item.settled) {
        _settle(
          item,
          _failureFor(
            item,
            PuzzleGenerationFailureReason.serviceDisposed,
            message: 'The generation service was disposed.',
          ),
        );
      }
    }

    await Future.wait(active.map((item) => item.cleaned.future));
  }
}

PuzzleGenerationFailureReason? _parseDomainFailureReason(String value) {
  final reason = switch (value) {
    'attemptsExhausted' => GenerationFailureReason.attemptsExhausted,
    'timedOut' => GenerationFailureReason.timedOut,
    'searchBudgetExhausted' => GenerationFailureReason.searchBudgetExhausted,
    _ => null,
  };
  return switch (reason) {
    GenerationFailureReason.attemptsExhausted =>
      PuzzleGenerationFailureReason.attemptsExhausted,
    GenerationFailureReason.timedOut => PuzzleGenerationFailureReason.timedOut,
    GenerationFailureReason.searchBudgetExhausted =>
      PuzzleGenerationFailureReason.searchBudgetExhausted,
    null => null,
  };
}

DifficultyLevel? _difficultyByName(String value) {
  for (final level in DifficultyLevel.values) {
    if (level.name == value) {
      return level;
    }
  }
  return null;
}

final class _IsolateGenerationTask implements PuzzleGenerationTask {
  _IsolateGenerationTask(this.id, this.result, this._cancel);

  @override
  final String id;

  @override
  final Future<PuzzleGenerationOutcome> result;

  final void Function() _cancel;

  @override
  void cancel() => _cancel();
}

final class _ActiveGeneration {
  _ActiveGeneration({
    required this.id,
    required this.request,
    required this.completer,
  });

  final String id;
  final PuzzleGenerationRequest request;
  final Completer<PuzzleGenerationOutcome> completer;
  final Completer<void> cleaned = Completer<void>();

  RawReceivePort? port;
  Isolate? isolate;
  Timer? watchdog;
  bool spawnCompleted = false;
  bool settled = false;
  bool released = false;
}
