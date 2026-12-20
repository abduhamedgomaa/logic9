import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/generator.dart';
import 'package:logic9/domain/sudoku/solver.dart';
import 'package:logic9/domain/sudoku/validator.dart';
import 'package:logic9/infrastructure/generation/generation_messages.dart';
import 'package:logic9/infrastructure/generation/isolate_puzzle_generation_service.dart';

import '../../../fixtures/sudoku_puzzles.dart';

void main() {
  late IsolatePuzzleGenerationService service;

  setUp(() {
    service = IsolatePuzzleGenerationService();
  });

  tearDown(() async {
    await service.dispose();
  });

  group('PuzzleGenerationRequest', () {
    test('rejects a non-positive watchdog timeout', () {
      expect(
        () => PuzzleGenerationRequest(
          seed: 1,
          config: GenerationConfig(difficulty: DifficultyLevel.easy),
          watchdogTimeout: Duration.zero,
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleGenerationRequest(
          seed: 1,
          config: GenerationConfig(difficulty: DifficultyLevel.easy),
          watchdogTimeout: const Duration(milliseconds: -1),
        ),
        throwsArgumentError,
      );
    });
  });

  group('IsolatePuzzleGenerationService', () {
    test('generates a puzzle in a worker isolate', () async {
      final task = _start(service, seed: 1);
      final outcome = await task.result.timeout(const Duration(seconds: 15));

      expect(outcome, isA<PuzzleGenerationSucceeded>());
      final success = outcome as PuzzleGenerationSucceeded;
      expect(success.puzzle.seed, 1);
      expect(success.puzzle.difficulty, DifficultyLevel.easy);
      expect(
        success.puzzle.clueCount,
        inInclusiveRange(
          DifficultyLevel.easy.minClueCount,
          DifficultyLevel.easy.maxClueCount,
        ),
      );
      expect(
        const SudokuValidator().validate(success.puzzle.puzzle).isValid,
        isTrue,
      );
      expect(
        const SudokuValidator().validate(success.puzzle.solution).isSolved,
        isTrue,
      );
      expect(const SudokuSolver().countSolutions(success.puzzle.puzzle), 1);
      expect(success.attempts, greaterThan(0));
      expect(success.searchNodes, greaterThan(0));

      await _waitForIdle(service);
    });

    test('maps a domain search-budget failure', () async {
      final task = _start(service, maxSearchNodes: 1);
      final outcome = await task.result.timeout(const Duration(seconds: 15));

      expect(outcome, isA<PuzzleGenerationFailed>());
      final failure = outcome as PuzzleGenerationFailed;
      expect(
        failure.reason,
        PuzzleGenerationFailureReason.searchBudgetExhausted,
      );
      expect(failure.seed, 1);
      expect(failure.requestedDifficulty, DifficultyLevel.easy);
      expect(failure.attempts, greaterThan(0));
      expect(failure.searchNodes, greaterThan(0));

      await _waitForIdle(service);
    });

    test('cancels a task before the worker starts', () async {
      final task = _start(service, seed: 4, difficulty: DifficultyLevel.hard);
      task.cancel();

      final outcome = await task.result.timeout(const Duration(seconds: 5));

      expect(outcome, isA<PuzzleGenerationCanceled>());
      await _waitForIdle(service);
    });

    test('cancels a running worker by killing its isolate', () async {
      final local = IsolatePuzzleGenerationService(entrypoint: _busyEntrypoint);
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local, watchdogTimeout: const Duration(seconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      task.cancel();
      task.cancel();

      final outcome = await task.result.timeout(const Duration(seconds: 2));

      expect(outcome, isA<PuzzleGenerationCanceled>());
      await _waitForIdle(local);
    });

    test('a late cancel cannot change a settled result', () async {
      final task = _start(service, seed: 1);
      final outcome = await task.result.timeout(const Duration(seconds: 15));

      expect(outcome, isA<PuzzleGenerationSucceeded>());
      task.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(await task.result, same(outcome));
    });

    test('watchdog kills a worker that ignores its domain budget', () async {
      final local = IsolatePuzzleGenerationService(entrypoint: _busyEntrypoint);
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(
        local,
        watchdogTimeout: const Duration(milliseconds: 100),
      );
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationFailed>());
      final failure = outcome as PuzzleGenerationFailed;
      expect(failure.reason, PuzzleGenerationFailureReason.watchdogTimeout);
      expect(failure.message, contains('did not finish'));

      await _waitForIdle(local);
    });

    test('reports an unexpected worker exit', () async {
      final local = IsolatePuzzleGenerationService(
        entrypoint: _exitWithoutResultEntrypoint,
      );
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local);
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationFailed>());
      final failure = outcome as PuzzleGenerationFailed;
      expect(failure.reason, PuzzleGenerationFailureReason.workerExited);
      expect(failure.message, contains('without a result'));

      await _waitForIdle(local);
    });

    test('sends a result and then exits normally', () async {
      final local = IsolatePuzzleGenerationService(
        entrypoint: _sendThenExitEntrypoint,
      );
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local);
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationSucceeded>());
      expect((outcome as PuzzleGenerationSucceeded).puzzle.seed, 1);

      await _waitForIdle(local);
    });

    test('settles a result even when the worker keeps running', () async {
      final local = IsolatePuzzleGenerationService(
        entrypoint: _sendThenHangEntrypoint,
      );
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local, watchdogTimeout: const Duration(seconds: 10));
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationSucceeded>());
      await _waitForIdle(local);
    });

    test('reports an uncaught worker error', () async {
      final local = IsolatePuzzleGenerationService(
        entrypoint: _throwingEntrypoint,
      );
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local);
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationFailed>());
      final failure = outcome as PuzzleGenerationFailed;
      expect(failure.reason, PuzzleGenerationFailureReason.workerError);
      expect(failure.message, contains('worker boom'));

      await _waitForIdle(local);
    });

    test('reports a spawn failure and releases resources', () async {
      final unsendable = ReceivePort();
      addTearDown(unsendable.close);
      final local = IsolatePuzzleGenerationService(
        entrypoint: (GenerationSpawnMessage message) {
          if (unsendable.hashCode == 0) {
            message.replyPort.send(null);
          }
        },
      );
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local);
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationFailed>());
      final failure = outcome as PuzzleGenerationFailed;
      expect(failure.reason, PuzzleGenerationFailureReason.workerError);
      expect(failure.message, contains('Failed to start'));
      expect(local.activeRequestCount, 0);

      await _waitForIdle(local);
    });

    test('maps a worker-reported error to workerError', () async {
      final local = IsolatePuzzleGenerationService(
        entrypoint: _workerErrorResponseEntrypoint,
      );
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local);
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationFailed>());
      final failure = outcome as PuzzleGenerationFailed;
      expect(failure.reason, PuzzleGenerationFailureReason.workerError);
      expect(failure.message, 'worker boom');

      await _waitForIdle(local);
    });

    test('rejects an unknown worker response', () async {
      final local = IsolatePuzzleGenerationService(
        entrypoint: _wrongTypeEntrypoint,
      );
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local);
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationFailed>());
      final failure = outcome as PuzzleGenerationFailed;
      expect(failure.reason, PuzzleGenerationFailureReason.invalidResponse);

      await _waitForIdle(local);
    });

    test('rejects a success response with an invalid board', () async {
      final local = IsolatePuzzleGenerationService(
        entrypoint: _malformedSuccessEntrypoint,
      );
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local);
      final outcome = await task.result.timeout(const Duration(seconds: 3));

      expect(outcome, isA<PuzzleGenerationFailed>());
      final failure = outcome as PuzzleGenerationFailed;
      expect(failure.reason, PuzzleGenerationFailureReason.invalidResponse);
      expect(failure.message, contains('invalid success response'));

      await _waitForIdle(local);
    });

    test('dispose cancels active tasks and releases resources', () async {
      final local = IsolatePuzzleGenerationService(entrypoint: _busyEntrypoint);
      addTearDown(() async {
        await local.dispose();
      });

      final task = _start(local, watchdogTimeout: const Duration(seconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await local.dispose();
      await local.dispose();

      final outcome = await task.result.timeout(const Duration(seconds: 2));

      expect(outcome, isA<PuzzleGenerationFailed>());
      expect(
        (outcome as PuzzleGenerationFailed).reason,
        PuzzleGenerationFailureReason.serviceDisposed,
      );
      expect(local.activeRequestCount, 0);
      expect(local.isDisposed, isTrue);
      expect(() => _start(local), throwsStateError);
    });

    test('dispose cancels several active tasks', () async {
      final local = IsolatePuzzleGenerationService(entrypoint: _busyEntrypoint);
      addTearDown(() async {
        await local.dispose();
      });

      final tasks = [
        _start(local, seed: 1, watchdogTimeout: const Duration(seconds: 10)),
        _start(local, seed: 2, watchdogTimeout: const Duration(seconds: 10)),
        _start(local, seed: 3, watchdogTimeout: const Duration(seconds: 10)),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await local.dispose();

      final outcomes = await Future.wait(
        tasks.map((task) => task.result),
      ).timeout(const Duration(seconds: 3));

      for (final outcome in outcomes) {
        expect(outcome, isA<PuzzleGenerationFailed>());
        expect(
          (outcome as PuzzleGenerationFailed).reason,
          PuzzleGenerationFailureReason.serviceDisposed,
        );
      }
      expect(local.activeRequestCount, 0);
    });

    test('runs independent tasks in separate isolates', () async {
      final first = _start(service, seed: 1);
      final second = _start(service, seed: 2);

      final outcomes = await Future.wait([
        first.result,
        second.result,
      ]).timeout(const Duration(seconds: 15));

      expect(outcomes, everyElement(isA<PuzzleGenerationSucceeded>()));
      expect(service.activeRequestCount, 0);
    });

    test('runs and cleans up an isolate on Windows', () async {
      final task = _start(service, seed: 7);
      final outcome = await task.result.timeout(const Duration(seconds: 15));

      expect(outcome, isA<PuzzleGenerationSucceeded>());
      await _waitForIdle(service);
    }, skip: !Platform.isWindows);
  });
}

PuzzleGenerationTask _start(
  IsolatePuzzleGenerationService service, {
  int seed = 1,
  DifficultyLevel difficulty = DifficultyLevel.easy,
  int maxAttempts = 100,
  Duration timeLimit = const Duration(seconds: 30),
  int maxSearchSteps = 20000,
  int? maxSearchNodes,
  Duration? watchdogTimeout,
}) {
  return service.start(
    PuzzleGenerationRequest(
      seed: seed,
      config: GenerationConfig(
        difficulty: difficulty,
        maxAttempts: maxAttempts,
        timeLimit: timeLimit,
        maxSearchSteps: maxSearchSteps,
        maxSearchNodes: maxSearchNodes,
      ),
      watchdogTimeout: watchdogTimeout,
    ),
  );
}

Future<void> _waitForIdle(IsolatePuzzleGenerationService service) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (service.activeRequestCount > 0) {
    if (DateTime.now().isAfter(deadline)) {
      fail('The service did not release its isolate resources.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void _busyEntrypoint(GenerationSpawnMessage message) {
  var value = 0;
  for (;;) {
    value = (value + 1) & 0x7FFFFFFF;
  }
}

void _exitWithoutResultEntrypoint(GenerationSpawnMessage message) {}

void _throwingEntrypoint(GenerationSpawnMessage message) {
  throw StateError('worker boom');
}

void _wrongTypeEntrypoint(GenerationSpawnMessage message) {
  Isolate.exit(message.replyPort, 42);
}

void _workerErrorResponseEntrypoint(GenerationSpawnMessage message) {
  Isolate.exit(
    message.replyPort,
    const GenerationErrorDto(error: 'worker boom'),
  );
}

void _malformedSuccessEntrypoint(GenerationSpawnMessage message) {
  Isolate.exit(
    message.replyPort,
    const GenerationSuccessDto(
      puzzle: GeneratedPuzzleDto(
        puzzle: 'not-a-board',
        solution: 'not-a-board',
        difficulty: 'easy',
        seed: 1,
        generatorVersion: 1,
        classifierVersion: 1,
      ),
      attempts: 1,
      elapsedMicroseconds: 1,
      searchNodes: 1,
    ),
  );
}

const _classicSuccessDto = GenerationSuccessDto(
  puzzle: GeneratedPuzzleDto(
    puzzle: classicPuzzle,
    solution: classicSolution,
    difficulty: 'easy',
    seed: 1,
    generatorVersion: 1,
    classifierVersion: 1,
  ),
  attempts: 1,
  elapsedMicroseconds: 1,
  searchNodes: 1,
);

void _sendThenExitEntrypoint(GenerationSpawnMessage message) {
  message.replyPort.send(_classicSuccessDto);
}

void _sendThenHangEntrypoint(GenerationSpawnMessage message) {
  message.replyPort.send(_classicSuccessDto);
  final keepAlive = ReceivePort();
  keepAlive.listen((Object? _) {});
}
