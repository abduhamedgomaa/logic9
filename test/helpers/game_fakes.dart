import 'dart:async';

import 'package:logic9/application/game/game_timer.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/generator.dart';

import '../fixtures/sudoku_puzzles.dart';

/// Deterministic generation service for application and widget tests.
final class FakePuzzleGenerationService implements PuzzleGenerationService {
  final List<FakePuzzleGenerationTask> tasks = <FakePuzzleGenerationTask>[];
  bool disposed = false;
  bool throwOnStart = false;
  Object? startError;

  @override
  PuzzleGenerationTask start(PuzzleGenerationRequest request) {
    if (disposed) {
      throw StateError('The generation service has been disposed.');
    }
    if (throwOnStart) {
      throw startError ?? StateError('The generation service failed to start.');
    }

    final task = FakePuzzleGenerationTask(request);
    tasks.add(task);
    return task;
  }

  @override
  Future<void> dispose() async {
    if (disposed) {
      return;
    }
    disposed = true;
    for (final task in List<FakePuzzleGenerationTask>.of(tasks)) {
      task.completeWith(
        PuzzleGenerationFailed(
          reason: PuzzleGenerationFailureReason.serviceDisposed,
          requestedDifficulty: task.request.config.difficulty,
          seed: task.request.seed,
        ),
      );
    }
  }
}

/// Manually completed generation task.
final class FakePuzzleGenerationTask implements PuzzleGenerationTask {
  FakePuzzleGenerationTask(this.request);

  final PuzzleGenerationRequest request;
  final Completer<PuzzleGenerationOutcome> _completer =
      Completer<PuzzleGenerationOutcome>();

  bool cancelCalled = false;
  bool completeOnCancel = true;

  @override
  String get id => 'fake-task-${request.seed}';

  @override
  Future<PuzzleGenerationOutcome> get result => _completer.future;

  bool get isCompleted => _completer.isCompleted;

  @override
  void cancel() {
    cancelCalled = true;
    if (completeOnCancel) {
      completeWith(const PuzzleGenerationCanceled());
    }
  }

  void succeed({
    SudokuBoard? puzzle,
    SudokuBoard? solution,
    DifficultyLevel? difficulty,
    int? seed,
    int generatorVersion = 1,
    int classifierVersion = 1,
  }) {
    completeWith(
      PuzzleGenerationSucceeded(
        puzzle: GeneratedPuzzle(
          puzzle: puzzle ?? classicPuzzleBoard(),
          solution: solution ?? classicSolutionBoard(),
          difficulty: difficulty ?? request.config.difficulty,
          seed: seed ?? request.seed,
          generatorVersion: generatorVersion,
          classifierVersion: classifierVersion,
        ),
        attempts: 1,
        elapsed: const Duration(milliseconds: 1),
        searchNodes: 1,
      ),
    );
  }

  void fail({required PuzzleGenerationFailureReason reason, String? message}) {
    completeWith(
      PuzzleGenerationFailed(
        reason: reason,
        requestedDifficulty: request.config.difficulty,
        seed: request.seed,
        message: message,
      ),
    );
  }

  void completeWith(PuzzleGenerationOutcome outcome) {
    if (!_completer.isCompleted) {
      _completer.complete(outcome);
    }
  }
}

/// Fully deterministic timer driven by tests.
final class FakeGameTimer implements GameTimer {
  Duration _elapsed = Duration.zero;
  bool _running = false;
  GameTimerCallback? _onElapsed;

  bool disposed = false;
  int startCount = 0;
  int stopCount = 0;
  int resetCount = 0;
  Duration? lastStartedAt;

  @override
  Duration get elapsed => _elapsed;

  @override
  bool get isRunning => _running;

  @override
  void start(Duration baseElapsed, GameTimerCallback onElapsed) {
    if (disposed) {
      throw StateError('The game timer has been disposed.');
    }
    startCount += 1;
    lastStartedAt = baseElapsed;
    _elapsed = baseElapsed;
    _running = true;
    _onElapsed = onElapsed;
  }

  @override
  Duration stop() {
    stopCount += 1;
    _running = false;
    _onElapsed = null;
    return _elapsed;
  }

  @override
  void reset() {
    resetCount += 1;
    _running = false;
    _elapsed = Duration.zero;
    _onElapsed = null;
  }

  @override
  void dispose() {
    disposed = true;
    _running = false;
    _onElapsed = null;
  }

  void advance(Duration duration) {
    if (!_running) {
      return;
    }
    _elapsed += duration;
    _onElapsed?.call(_elapsed);
  }
}
