import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/application/game/game_controller.dart';
import 'package:logic9/application/game/game_state.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/board_geometry.dart';
import 'package:logic9/domain/sudoku/candidates.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/techniques.dart';
import 'package:logic9/domain/sudoku/validator.dart';

import '../../../fixtures/sudoku_puzzles.dart';
import '../../../helpers/game_fakes.dart';

void main() {
  late FakePuzzleGenerationService service;
  late FakeGameTimer timer;
  late GameController controller;
  var sessionSerial = 0;

  setUp(() {
    service = FakePuzzleGenerationService();
    timer = FakeGameTimer();
    sessionSerial = 0;
    controller = GameController(
      generationService: service,
      timer: timer,
      seedSource: () => 4242,
      sessionIdSource: () => 'session-${++sessionSerial}',
    );
    addTearDown(() async {
      await controller.dispose();
    });
  });

  Future<GameSession> startReadyGame({
    DifficultyLevel difficulty = DifficultyLevel.easy,
    int seed = 1,
    SudokuBoard? puzzle,
    SudokuBoard? solution,
  }) async {
    controller.startNewGame(difficulty, seed: seed);
    expect(controller.state.status, GameStatus.generating);
    service.tasks.last.succeed(
      puzzle: puzzle,
      solution: solution,
      difficulty: difficulty,
      seed: seed,
    );
    await pumpEventQueue();
    expect(controller.state.status, GameStatus.ready);
    return controller.state.session!;
  }

  int firstEmptyIndexInBoard(SudokuBoard board) {
    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      if (!board.isGivenAt(index) && board.isEmptyAt(index)) {
        return index;
      }
    }
    throw StateError('The board has no empty player cell.');
  }

  int firstEmptyIndex(GameSession session) {
    return firstEmptyIndexInBoard(session.board);
  }

  int nthEmptyIndex(GameSession session, int position) {
    var seen = 0;
    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      final board = session.board;
      if (!board.isGivenAt(index) && board.isEmptyAt(index)) {
        if (seen == position) {
          return index;
        }
        seen += 1;
      }
    }
    throw StateError(
      'The board does not contain ${position + 1} empty player cells.',
    );
  }

  void expectSessionEquals(GameSession actual, GameSession expected) {
    expect(actual.id, expected.id);
    expect(actual.board, expected.board);
    expect(actual.solution, expected.solution);
    expect(actual.difficulty, expected.difficulty);
    expect(actual.seed, expected.seed);
    expect(actual.generatorVersion, expected.generatorVersion);
    expect(actual.classifierVersion, expected.classifierVersion);
    expect(actual.notes, expected.notes);
    expect(actual.hintedCells, expected.hintedCells);
    expect(actual.elapsed, expected.elapsed);
    expect(actual.mistakes, expected.mistakes);
    expect(actual.hintsUsed, expected.hintsUsed);
  }

  void finishGame() {
    final session = controller.state.session!;
    final board = session.board;
    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      if (board.isGivenAt(index)) {
        continue;
      }
      final expected = session.solution.valueAt(index);
      if (board.valueAt(index) == expected) {
        continue;
      }
      if (!board.isEmptyAt(index)) {
        expect(controller.clearCell(index), isTrue);
      }
      expect(controller.enterDigit(index, expected), isTrue);
    }
    expect(controller.state.status, GameStatus.completed);
  }

  group('generation lifecycle', () {
    test(
      'generates a new game and replaces the session after success',
      () async {
        controller.startNewGame(DifficultyLevel.easy, seed: 7);

        expect(controller.state.status, GameStatus.generating);
        expect(controller.state.session, isNull);
        expect(controller.state.lastGenerationError, isNull);
        expect(service.tasks, hasLength(1));
        expect(service.tasks.single.request.seed, 7);
        expect(
          service.tasks.single.request.config.difficulty,
          DifficultyLevel.easy,
        );
        expect(service.tasks.single.request.config.maxSearchNodes, isNull);
        expect(timer.isRunning, isFalse);

        service.tasks.single.succeed(seed: 7);
        await pumpEventQueue();

        final state = controller.state;
        expect(state.status, GameStatus.ready);
        final session = state.session!;
        expect(session.id, 'session-1');
        expect(session.board, classicPuzzleBoard());
        expect(session.solution, classicSolutionBoard());
        expect(session.difficulty, DifficultyLevel.easy);
        expect(session.seed, 7);
        expect(session.elapsed, Duration.zero);
        expect(session.mistakes, 0);
        expect(session.hintsUsed, 0);
        expect(session.notes, everyElement(0));
        expect(session.hintedCells, isEmpty);
        expect(state.lastGenerationError, isNull);
        expect(state.canUndo, isFalse);
        expect(state.canRedo, isFalse);
        expect(timer.isRunning, isTrue);
        expect(timer.lastStartedAt, Duration.zero);
      },
    );

    test('keeps the previous session untouched and pauses its timer while '
        'generating', () async {
      final initial = await startReadyGame();
      timer.advance(const Duration(seconds: 5));
      expect(controller.state.session!.elapsed, const Duration(seconds: 5));
      final previous = controller.state.session!;
      expect(previous.id, initial.id);
      expect(identical(previous, initial), isFalse);

      controller.startNewGame(DifficultyLevel.medium, seed: 2);

      expect(controller.state.status, GameStatus.generating);
      expect(controller.state.session, same(previous));
      expect(controller.state.session!.elapsed, const Duration(seconds: 5));
      expect(timer.isRunning, isFalse);

      timer.advance(const Duration(seconds: 3));
      expect(controller.state.session!.elapsed, const Duration(seconds: 5));

      service.tasks.last.succeed(seed: 2, difficulty: DifficultyLevel.medium);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expect(controller.state.session, isNot(same(previous)));
      expect(controller.state.session!.id, 'session-2');
      expect(controller.state.session!.seed, 2);
      expect(controller.state.session!.difficulty, DifficultyLevel.medium);
      expect(controller.state.session!.elapsed, Duration.zero);
      expect(timer.isRunning, isTrue);
      expect(timer.lastStartedAt, Duration.zero);
    });

    test('restores a ready session and its elapsed time on failure', () async {
      final previous = await startReadyGame();
      timer.advance(const Duration(seconds: 5));

      controller.startNewGame(DifficultyLevel.hard, seed: 2);
      service.tasks.last.fail(
        reason: PuzzleGenerationFailureReason.timedOut,
        message: 'timed out',
      );
      await pumpEventQueue();

      final state = controller.state;
      expect(state.status, GameStatus.ready);
      expect(state.session!.board, previous.board);
      expect(state.session!.notes, previous.notes);
      expect(state.session!.mistakes, previous.mistakes);
      expect(state.session!.hintsUsed, previous.hintsUsed);
      expect(state.session!.elapsed, const Duration(seconds: 5));
      expect(
        state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.timedOut,
      );
      expect(state.lastGenerationError!.difficulty, DifficultyLevel.hard);
      expect(state.lastGenerationError!.seed, 2);
      expect(state.lastGenerationError!.message, 'timed out');
      expect(timer.isRunning, isTrue);
      expect(timer.lastStartedAt, const Duration(seconds: 5));
    });

    test('restores a paused session without restarting the timer', () async {
      await startReadyGame();
      timer.advance(const Duration(seconds: 3));
      expect(controller.pause(), isTrue);
      final startsBefore = timer.startCount;

      controller.startNewGame(DifficultyLevel.easy, seed: 2);
      service.tasks.last.fail(
        reason: PuzzleGenerationFailureReason.watchdogTimeout,
      );
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.paused);
      expect(controller.state.session!.elapsed, const Duration(seconds: 3));
      expect(timer.isRunning, isFalse);
      expect(timer.startCount, startsBefore);
      expect(
        controller.state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.watchdogTimeout,
      );
    });

    test('restores a completed session without restarting the timer', () async {
      await startReadyGame();
      timer.advance(const Duration(seconds: 2));
      finishGame();
      final startsBefore = timer.startCount;
      final completedBoard = controller.state.session!.board;

      controller.startNewGame(DifficultyLevel.expert, seed: 2);
      service.tasks.last.fail(
        reason: PuzzleGenerationFailureReason.attemptsExhausted,
      );
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.completed);
      expect(controller.state.session!.board, completedBoard);
      expect(controller.state.session!.elapsed, const Duration(seconds: 2));
      expect(timer.isRunning, isFalse);
      expect(timer.startCount, startsBefore);
      expect(
        controller.state.lastGenerationError!.difficulty,
        DifficultyLevel.expert,
      );
    });

    test(
      'canceling from paused restores every session field, history, and timer '
      'state',
      () async {
        final initial = await startReadyGame();
        final mistakeIndex = nthEmptyIndex(initial, 0);
        final noteIndex = nthEmptyIndex(initial, 1);
        final wrong = initial.solution.valueAt(mistakeIndex) == 1 ? 2 : 1;
        final noteDigit = initial.solution.valueAt(noteIndex);

        expect(controller.enterDigit(mistakeIndex, wrong), isTrue);
        expect(controller.toggleNote(noteIndex, noteDigit), isTrue);
        timer.advance(const Duration(seconds: 4));
        expect(controller.pause(), isTrue);

        final previous = controller.state.session!;
        final startsBefore = timer.startCount;

        controller.startNewGame(DifficultyLevel.hard, seed: 2);
        service.tasks.last.completeOnCancel = false;
        controller.cancelGeneration();

        final restored = controller.state;
        expect(restored.status, GameStatus.paused);
        expect(restored.lastGenerationError, isNull);
        expect(restored.canUndo, isFalse);
        expect(restored.canRedo, isFalse);
        expectSessionEquals(restored.session!, previous);
        expect(restored.session!.mistakes, 1);
        expect(restored.session!.hintsUsed, 0);
        expect(restored.session!.elapsed, const Duration(seconds: 4));
        expect(timer.isRunning, isFalse);
        expect(timer.startCount, startsBefore);
        expect(service.tasks.last.cancelCalled, isTrue);

        service.tasks.last.succeed(seed: 2, difficulty: DifficultyLevel.hard);
        await pumpEventQueue();

        expect(controller.state.status, GameStatus.paused);
        expectSessionEquals(controller.state.session!, previous);

        expect(controller.resume(), isTrue);
        expect(controller.state.status, GameStatus.ready);
        expect(controller.state.canUndo, isTrue);
        expect(controller.state.canRedo, isFalse);
        expect(timer.lastStartedAt, const Duration(seconds: 4));

        expect(controller.undo(), isTrue);
        final undoneNote = controller.state.session!;
        expect(undoneNote.board.valueAt(noteIndex), 0);
        expect(undoneNote.hasNote(noteIndex, noteDigit), isFalse);
        expect(undoneNote.board.valueAt(mistakeIndex), wrong);
        expect(undoneNote.mistakes, 1);
        expect(undoneNote.hintsUsed, 0);
        expect(undoneNote.elapsed, const Duration(seconds: 4));
        expect(controller.state.canRedo, isTrue);

        expect(controller.redo(), isTrue);
        expect(controller.state.session!.hasNote(noteIndex, noteDigit), isTrue);
        expect(controller.state.canRedo, isFalse);

        expect(controller.undo(), isTrue);
        expect(controller.undo(), isTrue);
        final initialAgain = controller.state.session!;
        expect(initialAgain.board, initial.board);
        expect(initialAgain.notes, initial.notes);
        expect(initialAgain.mistakes, 1);
        expect(initialAgain.elapsed, const Duration(seconds: 4));
        expect(controller.state.canUndo, isFalse);
        expect(controller.state.canRedo, isTrue);
      },
    );

    test('canceling from completed restores every session field, history, and '
        'timer state', () async {
      await startReadyGame();
      final hint = controller.useHint();
      expect(hint, isNotNull);
      timer.advance(const Duration(seconds: 2));
      finishGame();

      final previous = controller.state.session!;
      expect(previous.hintsUsed, 1);
      expect(previous.hintedCells, contains(hint!.cellIndex));
      final startsBefore = timer.startCount;

      controller.startNewGame(DifficultyLevel.expert, seed: 2);
      service.tasks.last.completeOnCancel = false;
      controller.cancelGeneration();

      final restored = controller.state;
      expect(restored.status, GameStatus.completed);
      expect(restored.lastGenerationError, isNull);
      expect(restored.canUndo, isFalse);
      expect(restored.canRedo, isFalse);
      expectSessionEquals(restored.session!, previous);
      expect(restored.session!.hintsUsed, 1);
      expect(restored.session!.elapsed, const Duration(seconds: 2));
      expect(timer.isRunning, isFalse);
      expect(timer.startCount, startsBefore);
      expect(service.tasks.last.cancelCalled, isTrue);

      service.tasks.last.succeed(seed: 2, difficulty: DifficultyLevel.expert);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.completed);
      expectSessionEquals(controller.state.session!, previous);
      expect(timer.isRunning, isFalse);
      expect(timer.startCount, startsBefore);
    });

    test(
      'returns to idle on failure when there was no previous session',
      () async {
        controller.startNewGame(DifficultyLevel.easy, seed: 3);
        service.tasks.single.fail(
          reason: PuzzleGenerationFailureReason.searchBudgetExhausted,
        );
        await pumpEventQueue();

        expect(controller.state.status, GameStatus.idle);
        expect(controller.state.session, isNull);
        expect(
          controller.state.lastGenerationError!.reason,
          PuzzleGenerationFailureReason.searchBudgetExhausted,
        );
        expect(controller.state.canUndo, isFalse);
        expect(timer.isRunning, isFalse);
      },
    );

    test(
      'cancels generation and restores the previous state without an error',
      () async {
        await startReadyGame();
        timer.advance(const Duration(seconds: 4));
        final previous = controller.state.session!;

        controller.startNewGame(DifficultyLevel.easy, seed: 2);
        service.tasks.last.completeOnCancel = false;
        controller.cancelGeneration();

        expect(controller.state.status, GameStatus.ready);
        expect(controller.state.session!.board, previous.board);
        expect(controller.state.session!.elapsed, const Duration(seconds: 4));
        expect(controller.state.lastGenerationError, isNull);
        expect(timer.isRunning, isTrue);
        expect(timer.lastStartedAt, const Duration(seconds: 4));
        expect(service.tasks.last.cancelCalled, isTrue);

        service.tasks.last.succeed(seed: 2);
        await pumpEventQueue();

        expect(controller.state.status, GameStatus.ready);
        expect(controller.state.session!.board, previous.board);
        expect(controller.state.session!.elapsed, const Duration(seconds: 4));
      },
    );

    test('cancels to idle when no previous session exists', () async {
      controller.startNewGame(DifficultyLevel.easy, seed: 2);
      service.tasks.single.completeOnCancel = false;

      controller.cancelGeneration();

      expect(controller.state.status, GameStatus.idle);
      expect(controller.state.session, isNull);
      expect(controller.state.lastGenerationError, isNull);
      expect(timer.isRunning, isFalse);

      service.tasks.single.succeed(seed: 2);
      await pumpEventQueue();
      expect(controller.state.status, GameStatus.idle);
      expect(controller.state.session, isNull);
    });

    test(
      'leaving a ready session publishes idle and ignores later ticks',
      () async {
        await startReadyGame();
        expect(controller.useHint(), isNotNull);
        timer.advance(const Duration(seconds: 3));

        controller.leaveSession();

        final left = controller.state;
        expect(left.status, GameStatus.idle);
        expect(left.session, isNull);
        expect(left.lastGenerationError, isNull);
        expect(left.canUndo, isFalse);
        expect(left.canRedo, isFalse);
        expect(timer.isRunning, isFalse);

        timer.advance(const Duration(seconds: 10));
        await pumpEventQueue();
        expect(controller.state.status, GameStatus.idle);
        expect(controller.state.session, isNull);
        expect(controller.enterDigit(0, 1), isFalse);
        expect(controller.undo(), isFalse);
        expect(controller.resume(), isFalse);
      },
    );

    test(
      'leaving during generation discards the session and late results',
      () async {
        await startReadyGame();
        controller.startNewGame(DifficultyLevel.expert, seed: 2);
        final task = service.tasks.last;
        task.completeOnCancel = false;

        controller.leaveSession();

        expect(task.cancelCalled, isTrue);
        expect(controller.state.status, GameStatus.idle);
        expect(controller.state.session, isNull);
        expect(controller.state.lastGenerationError, isNull);
        expect(timer.isRunning, isFalse);

        task.succeed(seed: 2, difficulty: DifficultyLevel.expert);
        await pumpEventQueue();

        expect(controller.state.status, GameStatus.idle);
        expect(controller.state.session, isNull);
        expect(timer.isRunning, isFalse);
      },
    );

    test('ignores stale results from an earlier request', () async {
      final previous = await startReadyGame();

      controller.startNewGame(DifficultyLevel.easy, seed: 10);
      final first = service.tasks.last;
      first.completeOnCancel = false;

      controller.startNewGame(DifficultyLevel.medium, seed: 11);
      final second = service.tasks.last;
      expect(first.cancelCalled, isTrue);
      expect(second, isNot(same(first)));

      first.succeed(seed: 10);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.generating);
      expect(controller.state.session, same(previous));

      second.succeed(seed: 11, difficulty: DifficultyLevel.medium);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expect(controller.state.session!.seed, 11);
      expect(controller.state.session!.difficulty, DifficultyLevel.medium);
    });

    test(
      'a listener that starts a newer game during generating publication keeps '
      'ownership of the latest task',
      () async {
        var restarted = false;
        controller.addListener((state) {
          if (!restarted && state.status == GameStatus.generating) {
            restarted = true;
            controller.startNewGame(DifficultyLevel.hard, seed: 22);
          }
        });

        controller.startNewGame(DifficultyLevel.easy, seed: 21);

        expect(restarted, isTrue);
        expect(service.tasks, hasLength(1));
        expect(service.tasks.single.request.seed, 22);
        expect(
          service.tasks.single.request.config.difficulty,
          DifficultyLevel.hard,
        );
        expect(controller.state.status, GameStatus.generating);
        expect(controller.state.session, isNull);

        service.tasks.single.succeed(
          seed: 22,
          difficulty: DifficultyLevel.hard,
        );
        await pumpEventQueue();

        expect(controller.state.status, GameStatus.ready);
        expect(controller.state.session!.seed, 22);
        expect(controller.state.session!.difficulty, DifficultyLevel.hard);
        expect(timer.isRunning, isTrue);
      },
    );

    test('a listener that cancels during generating publication prevents the '
        'request from starting', () async {
      var canceled = false;
      controller.addListener((state) {
        if (!canceled && state.status == GameStatus.generating) {
          canceled = true;
          controller.cancelGeneration();
        }
      });

      controller.startNewGame(DifficultyLevel.easy, seed: 21);

      expect(canceled, isTrue);
      expect(service.tasks, isEmpty);
      expect(controller.state.status, GameStatus.idle);
      expect(controller.state.session, isNull);
      expect(timer.isRunning, isFalse);

      await pumpEventQueue();

      expect(service.tasks, isEmpty);
      expect(controller.state.status, GameStatus.idle);
    });

    test('keeps the original backup across sequential requests', () async {
      final previous = await startReadyGame();
      timer.advance(const Duration(seconds: 3));

      controller.startNewGame(DifficultyLevel.easy, seed: 10);
      service.tasks.last.completeOnCancel = false;
      controller.startNewGame(DifficultyLevel.hard, seed: 11);

      service.tasks.last.fail(reason: PuzzleGenerationFailureReason.timedOut);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expect(controller.state.session!.board, previous.board);
      expect(controller.state.session!.elapsed, const Duration(seconds: 3));
      expect(controller.state.lastGenerationError!.seed, 11);
      expect(timer.isRunning, isTrue);
      expect(timer.lastStartedAt, const Duration(seconds: 3));
    });

    test('treats an invalid generated puzzle as a failure', () async {
      final previous = await startReadyGame();
      timer.advance(const Duration(seconds: 1));

      controller.startNewGame(DifficultyLevel.easy, seed: 5);
      service.tasks.last.succeed(seed: 5, solution: SudokuBoard.empty());
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expect(controller.state.session!.board, previous.board);
      expect(controller.state.session!.elapsed, const Duration(seconds: 1));
      expect(
        controller.state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.invalidResponse,
      );
      expect(
        controller.state.lastGenerationError!.message,
        contains('incomplete'),
      );
      expect(timer.isRunning, isTrue);
    });

    test('rejects a result with a different seed or difficulty', () async {
      await startReadyGame();

      controller.startNewGame(DifficultyLevel.easy, seed: 5);
      service.tasks.last.succeed(seed: 6);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expect(
        controller.state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.invalidResponse,
      );
      expect(controller.state.lastGenerationError!.message, contains('seed'));

      controller.startNewGame(DifficultyLevel.hard, seed: 7);
      service.tasks.last.succeed(seed: 7, difficulty: DifficultyLevel.easy);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expect(
        controller.state.lastGenerationError!.message,
        contains('difficulty'),
      );
    });

    test('rejects a generated given that contradicts the solution', () async {
      await startReadyGame();

      final values = List<int>.of(classicPuzzleBoard().values);
      values[0] = 1;
      final mismatchedPuzzle = SudokuBoard.fromValues(
        values,
        givens: classicPuzzleBoard().givens,
      );

      controller.startNewGame(DifficultyLevel.easy, seed: 5);
      service.tasks.last.succeed(seed: 5, puzzle: mismatchedPuzzle);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expect(
        controller.state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.invalidResponse,
      );
      expect(
        controller.state.lastGenerationError!.message,
        contains('contradicts'),
      );
    });

    test('rejects a generated puzzle with no empty cells', () async {
      await startReadyGame();

      controller.startNewGame(DifficultyLevel.easy, seed: 5);
      service.tasks.last.succeed(seed: 5, puzzle: classicSolutionBoard());
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expect(
        controller.state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.invalidResponse,
      );
      expect(
        controller.state.lastGenerationError!.message,
        contains('no empty'),
      );
    });

    test('rejects a complete but invalid solution', () async {
      await startReadyGame();
      timer.advance(const Duration(seconds: 1));
      final previous = controller.state.session!;

      final values = List<int>.of(classicSolutionBoard().values);
      final first = values[0];
      values[0] = values[1];
      values[1] = first;
      final invalidSolution = SudokuBoard.fromValues(values);

      controller.startNewGame(DifficultyLevel.easy, seed: 5);
      service.tasks.last.succeed(seed: 5, solution: invalidSolution);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expectSessionEquals(controller.state.session!, previous);
      expect(
        controller.state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.invalidResponse,
      );
      expect(
        controller.state.lastGenerationError!.message,
        contains('solution is invalid'),
      );
      expect(timer.isRunning, isTrue);
    });

    test('rejects a generated puzzle that contains conflicts', () async {
      final previous = await startReadyGame();

      final values = List<int>.of(classicPuzzleBoard().values);
      values[2] = 5;
      final conflictingPuzzle = SudokuBoard.fromPuzzle(values);

      controller.startNewGame(DifficultyLevel.easy, seed: 5);
      service.tasks.last.succeed(seed: 5, puzzle: conflictingPuzzle);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expectSessionEquals(controller.state.session!, previous);
      expect(
        controller.state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.invalidResponse,
      );
      expect(
        controller.state.lastGenerationError!.message,
        contains('contains conflicts'),
      );
    });

    test('rejects a generated puzzle with a non-given entry', () async {
      final previous = await startReadyGame();

      final puzzle = classicPuzzleBoard();
      final values = List<int>.of(puzzle.values);
      values[2] = classicSolutionBoard().valueAt(2);
      final puzzleWithPlayerValue = SudokuBoard.fromValues(
        values,
        givens: puzzle.givens,
      );

      controller.startNewGame(DifficultyLevel.easy, seed: 5);
      service.tasks.last.succeed(seed: 5, puzzle: puzzleWithPlayerValue);
      await pumpEventQueue();

      expect(controller.state.status, GameStatus.ready);
      expectSessionEquals(controller.state.session!, previous);
      expect(
        controller.state.lastGenerationError!.reason,
        PuzzleGenerationFailureReason.invalidResponse,
      );
      expect(
        controller.state.lastGenerationError!.message,
        contains('non-given entry'),
      );
    });

    test(
      'rejects an empty session id and restores the previous session',
      () async {
        final localService = FakePuzzleGenerationService();
        final localTimer = FakeGameTimer();
        var sessionCount = 0;
        final local = GameController(
          generationService: localService,
          timer: localTimer,
          seedSource: () => 1,
          sessionIdSource: () => sessionCount++ == 0 ? 'valid-session' : '',
        );
        addTearDown(() async {
          await local.dispose();
        });

        local.startNewGame(DifficultyLevel.easy, seed: 1);
        localService.tasks.single.succeed(seed: 1);
        await pumpEventQueue();

        expect(local.state.status, GameStatus.ready);
        expect(local.state.session!.id, 'valid-session');
        localTimer.advance(const Duration(seconds: 2));
        final previous = local.state.session!;

        local.startNewGame(DifficultyLevel.easy, seed: 2);
        localService.tasks.last.succeed(seed: 2);
        await pumpEventQueue();

        expect(local.state.status, GameStatus.ready);
        expectSessionEquals(local.state.session!, previous);
        expect(
          local.state.lastGenerationError!.reason,
          PuzzleGenerationFailureReason.invalidResponse,
        );
        expect(
          local.state.lastGenerationError!.message,
          contains('session is invalid'),
        );
        expect(localTimer.isRunning, isTrue);
        expect(localTimer.lastStartedAt, const Duration(seconds: 2));
      },
    );

    test(
      'treats a synchronous start failure as a generation failure',
      () async {
        await startReadyGame();
        timer.advance(const Duration(seconds: 2));
        service
          ..throwOnStart = true
          ..startError = StateError('cannot start');

        controller.startNewGame(DifficultyLevel.easy, seed: 9);

        expect(controller.state.status, GameStatus.ready);
        expect(controller.state.session!.elapsed, const Duration(seconds: 2));
        expect(
          controller.state.lastGenerationError!.reason,
          PuzzleGenerationFailureReason.workerError,
        );
        expect(
          controller.state.lastGenerationError!.message,
          contains('cannot start'),
        );
        expect(timer.isRunning, isTrue);
        expect(timer.lastStartedAt, const Duration(seconds: 2));
      },
    );

    test(
      'clears the previous generation error when a new attempt starts',
      () async {
        controller.startNewGame(DifficultyLevel.easy, seed: 1);
        service.tasks.single.fail(
          reason: PuzzleGenerationFailureReason.timedOut,
        );
        await pumpEventQueue();

        expect(controller.state.status, GameStatus.idle);
        expect(controller.state.lastGenerationError, isNotNull);

        controller.startNewGame(DifficultyLevel.easy, seed: 2);

        expect(controller.state.status, GameStatus.generating);
        expect(controller.state.lastGenerationError, isNull);
      },
    );

    test(
      'dispose cancels tasks, releases dependencies, and ignores events',
      () async {
        var notifications = 0;
        void listener(GameState state) {
          notifications += 1;
        }

        controller.addListener(listener);
        controller.startNewGame(DifficultyLevel.easy, seed: 1);
        final task = service.tasks.single;
        task.completeOnCancel = false;
        final notificationsBeforeDispose = notifications;

        await controller.dispose();

        expect(controller.isDisposed, isTrue);
        expect(task.cancelCalled, isTrue);
        expect(timer.disposed, isTrue);
        expect(service.disposed, isTrue);

        task.succeed(seed: 1);
        await pumpEventQueue();

        expect(notifications, notificationsBeforeDispose);
        expect(controller.state.status, GameStatus.generating);

        await controller.dispose();
        expect(
          () => controller.startNewGame(DifficultyLevel.easy),
          throwsStateError,
        );
      },
    );

    test('notifies listeners until they are removed', () async {
      final states = <GameState>[];
      void listener(GameState state) {
        states.add(state);
      }

      controller.addListener(listener);
      controller.startNewGame(DifficultyLevel.easy, seed: 1);
      expect(states.single.status, GameStatus.generating);

      service.tasks.single.succeed(seed: 1);
      await pumpEventQueue();
      expect(states.last.status, GameStatus.ready);

      controller.removeListener(listener);
      controller.pause();
      expect(states.last.status, GameStatus.ready);
    });

    test(
      'does not start the timer when a listener pauses on success',
      () async {
        var paused = false;
        void listener(GameState state) {
          if (!paused && state.status == GameStatus.ready) {
            paused = true;
            expect(controller.pause(), isTrue);
          }
        }

        controller.addListener(listener);
        controller.startNewGame(DifficultyLevel.easy, seed: 1);
        service.tasks.single.succeed(seed: 1);
        await pumpEventQueue();

        expect(paused, isTrue);
        expect(controller.state.status, GameStatus.paused);
        expect(timer.isRunning, isFalse);
      },
    );

    test('isolates listener exceptions during generation and success '
        'publication', () async {
      final errors = <Object>[];
      final localService = FakePuzzleGenerationService();
      final localTimer = FakeGameTimer();
      final local = GameController(
        generationService: localService,
        timer: localTimer,
        seedSource: () => 1,
        sessionIdSource: () => 'local-session',
        listenerErrorHandler: (error, stackTrace) => errors.add(error),
      );
      addTearDown(() async {
        await local.dispose();
      });

      final statuses = <GameStatus>[];
      local.addListener((state) {
        throw StateError('listener failure');
      });
      local.addListener((state) => statuses.add(state.status));

      local.startNewGame(DifficultyLevel.easy, seed: 1);

      expect(errors, hasLength(1));
      expect(errors.single, isA<StateError>());
      expect(statuses, [GameStatus.generating]);
      expect(local.state.status, GameStatus.generating);
      expect(localService.tasks, hasLength(1));
      expect(localTimer.isRunning, isFalse);

      localService.tasks.single.succeed(seed: 1);
      await pumpEventQueue();

      expect(errors, hasLength(2));
      expect(statuses, [GameStatus.generating, GameStatus.ready]);
      expect(local.state.status, GameStatus.ready);
      expect(localTimer.isRunning, isTrue);
    });

    test('reports listener errors to the current zone by default', () async {
      final errors = <Object>[];
      late FakePuzzleGenerationService localService;
      late FakeGameTimer localTimer;
      late GameController local;

      runZonedGuarded(
        () {
          localService = FakePuzzleGenerationService();
          localTimer = FakeGameTimer();
          local = GameController(
            generationService: localService,
            timer: localTimer,
            seedSource: () => 1,
            sessionIdSource: () => 'zoned-session',
          );
          local.addListener((state) {
            throw StateError('listener failure');
          });
          local.startNewGame(DifficultyLevel.easy, seed: 1);
        },
        (error, stackTrace) {
          errors.add(error);
        },
      );

      expect(errors, hasLength(1));
      expect(local.state.status, GameStatus.generating);
      expect(localService.tasks, hasLength(1));
      expect(localTimer.isRunning, isFalse);

      localService.tasks.single.succeed(seed: 1);
      await pumpEventQueue();

      expect(errors, hasLength(2));
      expect(local.state.status, GameStatus.ready);
      expect(localTimer.isRunning, isTrue);

      await local.dispose();
    });

    test(
      'restarts the timer when a listener throws on a failure restore',
      () async {
        final errors = <Object>[];
        final localService = FakePuzzleGenerationService();
        final localTimer = FakeGameTimer();
        final local = GameController(
          generationService: localService,
          timer: localTimer,
          seedSource: () => 1,
          sessionIdSource: () => 'local-session',
          listenerErrorHandler: (error, stackTrace) => errors.add(error),
        );
        addTearDown(() async {
          await local.dispose();
        });

        local.startNewGame(DifficultyLevel.easy, seed: 1);
        localService.tasks.single.succeed(seed: 1);
        await pumpEventQueue();
        localTimer.advance(const Duration(seconds: 3));
        expect(local.state.session!.elapsed, const Duration(seconds: 3));

        var throwOnReady = false;
        local.addListener((state) {
          if (throwOnReady && state.status == GameStatus.ready) {
            throw StateError('ready listener failure');
          }
        });

        throwOnReady = true;
        local.startNewGame(DifficultyLevel.hard, seed: 2);
        localService.tasks.last.fail(
          reason: PuzzleGenerationFailureReason.timedOut,
        );
        await pumpEventQueue();

        expect(errors, hasLength(1));
        expect(local.state.status, GameStatus.ready);
        expect(local.state.session!.elapsed, const Duration(seconds: 3));
        expect(
          local.state.lastGenerationError!.reason,
          PuzzleGenerationFailureReason.timedOut,
        );
        expect(localTimer.isRunning, isTrue);
        expect(localTimer.lastStartedAt, const Duration(seconds: 3));
      },
    );

    test(
      'starts the timer when a listener throws on resume publication',
      () async {
        final errors = <Object>[];
        final localService = FakePuzzleGenerationService();
        final localTimer = FakeGameTimer();
        final local = GameController(
          generationService: localService,
          timer: localTimer,
          seedSource: () => 1,
          sessionIdSource: () => 'local-session',
          listenerErrorHandler: (error, stackTrace) => errors.add(error),
        );
        addTearDown(() async {
          await local.dispose();
        });

        local.startNewGame(DifficultyLevel.easy, seed: 1);
        localService.tasks.single.succeed(seed: 1);
        await pumpEventQueue();
        localTimer.advance(const Duration(seconds: 2));
        expect(local.pause(), isTrue);
        expect(localTimer.isRunning, isFalse);

        local.addListener((state) {
          if (state.status == GameStatus.ready) {
            throw StateError('resume listener failure');
          }
        });

        expect(local.resume(), isTrue);

        expect(errors, hasLength(1));
        expect(local.state.status, GameStatus.ready);
        expect(localTimer.isRunning, isTrue);
        expect(localTimer.lastStartedAt, const Duration(seconds: 2));
      },
    );
  });

  group('timer and status', () {
    test('pauses at the exact elapsed time and resumes from it', () async {
      await startReadyGame();
      timer.advance(const Duration(seconds: 5));

      expect(controller.pause(), isTrue);
      expect(controller.state.status, GameStatus.paused);
      expect(controller.state.session!.elapsed, const Duration(seconds: 5));
      expect(timer.isRunning, isFalse);
      expect(controller.pause(), isFalse);

      timer.advance(const Duration(seconds: 4));
      expect(controller.state.session!.elapsed, const Duration(seconds: 5));

      expect(controller.resume(), isTrue);
      expect(controller.state.status, GameStatus.ready);
      expect(timer.isRunning, isTrue);
      expect(timer.lastStartedAt, const Duration(seconds: 5));
      expect(controller.resume(), isFalse);

      timer.advance(const Duration(seconds: 2));
      expect(controller.state.session!.elapsed, const Duration(seconds: 7));
    });

    test('canUndo and canRedo require ready status and history', () async {
      final session = await startReadyGame();
      final index = firstEmptyIndex(session);
      final correct = session.solution.valueAt(index);
      final wrong = correct == 1 ? 2 : 1;

      expect(controller.state.canUndo, isFalse);
      expect(controller.state.canRedo, isFalse);

      expect(controller.enterDigit(index, wrong), isTrue);
      expect(controller.state.canUndo, isTrue);
      expect(controller.state.canRedo, isFalse);

      expect(controller.undo(), isTrue);
      expect(controller.state.canUndo, isFalse);
      expect(controller.state.canRedo, isTrue);

      expect(controller.pause(), isTrue);
      expect(controller.state.status, GameStatus.paused);
      expect(controller.state.canUndo, isFalse);
      expect(controller.state.canRedo, isFalse);
      expect(controller.undo(), isFalse);
      expect(controller.redo(), isFalse);

      expect(controller.resume(), isTrue);
      expect(controller.state.status, GameStatus.ready);
      expect(controller.state.canUndo, isFalse);
      expect(controller.state.canRedo, isTrue);

      controller.startNewGame(DifficultyLevel.easy, seed: 2);
      expect(controller.state.status, GameStatus.generating);
      expect(controller.state.canUndo, isFalse);
      expect(controller.state.canRedo, isFalse);

      controller.cancelGeneration();
      expect(controller.state.status, GameStatus.ready);
      expect(controller.state.canUndo, isFalse);
      expect(controller.state.canRedo, isTrue);
    });

    test('rejects gameplay commands outside ready status', () async {
      final session = await startReadyGame();
      final index = firstEmptyIndex(session);
      expect(controller.pause(), isTrue);

      expect(controller.enterDigit(index, 1), isFalse);
      expect(controller.clearCell(index), isFalse);
      expect(controller.toggleNote(index, 1), isFalse);
      expect(controller.applyAutoNotes(), isFalse);
      expect(controller.useHint(), isNull);
      expect(controller.undo(), isFalse);
      expect(controller.redo(), isFalse);

      expect(controller.resume(), isTrue);
      controller.startNewGame(DifficultyLevel.easy, seed: 2);
      expect(controller.state.status, GameStatus.generating);
      expect(controller.pause(), isFalse);
      expect(controller.resume(), isFalse);
      expect(controller.enterDigit(index, 1), isFalse);
      expect(controller.toggleNote(index, 1), isFalse);
      expect(controller.useHint(), isNull);
    });
  });

  group('board edits', () {
    test(
      'enters a correct digit, clears its notes, and records history',
      () async {
        final session = await startReadyGame();
        final index = firstEmptyIndex(session);
        final digit = session.solution.valueAt(index);
        expect(controller.toggleNote(index, digit), isTrue);
        expect(controller.state.session!.hasNote(index, digit), isTrue);

        expect(controller.enterDigit(index, digit), isTrue);

        final updated = controller.state.session!;
        expect(updated.board.valueAt(index), digit);
        expect(updated.board.isGivenAt(index), isFalse);
        expect(updated.notes[index], 0);
        expect(updated.mistakes, 0);
        expect(controller.state.canUndo, isTrue);
        expect(controller.state.canRedo, isFalse);
      },
    );

    test('counts a wrong digit as a mistake without ending the game', () async {
      final session = await startReadyGame();
      final index = firstEmptyIndex(session);
      final correct = session.solution.valueAt(index);
      final wrong = correct == 1 ? 2 : 1;

      expect(controller.enterDigit(index, wrong), isTrue);
      expect(controller.state.status, GameStatus.ready);
      expect(controller.state.session!.mistakes, 1);
      expect(controller.state.session!.board.valueAt(index), wrong);

      expect(controller.enterDigit(index, wrong), isFalse);
      expect(controller.state.session!.mistakes, 1);

      expect(controller.clearCell(index), isTrue);
      expect(controller.state.session!.board.valueAt(index), 0);
      expect(controller.state.session!.mistakes, 1);

      expect(controller.enterDigit(index, wrong), isTrue);
      expect(controller.state.session!.mistakes, 2);
    });

    test('ignores givens and validates cell and digit ranges', () async {
      await startReadyGame();

      expect(controller.enterDigit(0, 1), isFalse);
      expect(controller.clearCell(0), isFalse);
      expect(controller.toggleNote(0, 1), isFalse);
      expect(() => controller.enterDigit(-1, 1), throwsRangeError);
      expect(() => controller.enterDigit(81, 1), throwsRangeError);
      expect(() => controller.enterDigit(2, 0), throwsRangeError);
      expect(() => controller.enterDigit(2, 10), throwsRangeError);
      expect(() => controller.toggleNote(2, 0), throwsRangeError);
    });

    test('completes the game when the final correct cell is entered', () async {
      await startReadyGame();
      timer.advance(const Duration(seconds: 2));

      finishGame();

      final state = controller.state;
      expect(state.status, GameStatus.completed);
      expect(state.session!.board.isComplete, isTrue);
      expect(
        const SudokuValidator().validate(state.session!.board).isSolved,
        isTrue,
      );
      expect(state.session!.elapsed, const Duration(seconds: 2));
      expect(state.session!.mistakes, 0);
      expect(timer.isRunning, isFalse);

      final index = firstEmptyIndexInBoard(state.session!.puzzle);
      expect(controller.enterDigit(index, 1), isFalse);
      expect(controller.clearCell(index), isFalse);
      expect(controller.toggleNote(index, 1), isFalse);
      expect(controller.pause(), isFalse);
      expect(controller.resume(), isFalse);
      expect(controller.undo(), isFalse);
      expect(controller.redo(), isFalse);
      expect(controller.useHint(), isNull);
      expect(controller.applyAutoNotes(), isFalse);
    });

    test(
      'undo and redo restore board and notes without replaying counters',
      () async {
        final session = await startReadyGame();
        final index = firstEmptyIndex(session);
        final correct = session.solution.valueAt(index);
        final wrong = correct == 1 ? 2 : 1;

        expect(controller.toggleNote(index, correct), isTrue);
        expect(controller.enterDigit(index, wrong), isTrue);
        expect(controller.state.session!.mistakes, 1);

        expect(controller.undo(), isTrue);
        expect(controller.state.session!.board.valueAt(index), 0);
        expect(controller.state.session!.hasNote(index, correct), isTrue);
        expect(controller.state.session!.mistakes, 1);
        expect(controller.state.canRedo, isTrue);

        expect(controller.redo(), isTrue);
        expect(controller.state.session!.board.valueAt(index), wrong);
        expect(controller.state.session!.hasNote(index, correct), isFalse);
        expect(controller.state.session!.mistakes, 1);

        expect(controller.undo(), isTrue);
        expect(controller.enterDigit(index, correct), isTrue);
        expect(controller.state.session!.mistakes, 1);
        expect(controller.state.canRedo, isFalse);
      },
    );

    test(
      'hints reveal a correct cell and survive undo without losing the count',
      () async {
        final session = await startReadyGame();

        final hint = controller.useHint();
        expect(hint, isNotNull);
        final applied = controller.state.session!;
        expect(applied.board.valueAt(hint!.cellIndex), hint.digit);
        expect(hint.digit, session.solution.valueAt(hint.cellIndex));
        expect(applied.hintsUsed, 1);
        expect(applied.hintedCells, contains(hint.cellIndex));
        expect(applied.mistakes, 0);
        expect(controller.state.canUndo, isTrue);

        expect(controller.undo(), isTrue);
        final undone = controller.state.session!;
        expect(undone.board.isEmptyAt(hint.cellIndex), isTrue);
        expect(undone.hintedCells, isEmpty);
        expect(undone.hintsUsed, 1);

        expect(controller.redo(), isTrue);
        final redone = controller.state.session!;
        expect(redone.board.valueAt(hint.cellIndex), hint.digit);
        expect(redone.hintedCells, contains(hint.cellIndex));
        expect(redone.hintsUsed, 1);
      },
    );

    test(
      'falls back to the first empty cell when no Tier 1 step exists',
      () async {
        final session = await startReadyGame(puzzle: SudokuBoard.empty());

        expect(session.board.emptyCellCount, BoardGeometry.cellCount);

        final hint = controller.useHint();

        expect(hint, isNotNull);
        expect(hint!.cellIndex, 0);
        expect(hint.technique, isNull);
        expect(hint.digit, session.solution.valueAt(0));

        final applied = controller.state.session!;
        expect(applied.board.valueAt(0), hint.digit);
        expect(applied.hintedCells, {0});
        expect(applied.hintsUsed, 1);
      },
    );

    test(
      'ignores a Tier 1 step whose digit contradicts the solution',
      () async {
        await startReadyGame();

        expect(controller.enterDigit(2, 1), isTrue);
        final session = controller.state.session!;
        expect(session.board.valueAt(2), 1);
        expect(session.solution.valueAt(2), 4);
        expect(session.mistakes, 1);

        final masks = const CandidateCalculator().candidateMasks(session.board);
        final step = LogicalTechniques.findNakedSingle(
          session.board.values,
          masks,
        );
        expect(step, isNotNull);
        expect(step!.technique, SolvingTechnique.nakedSingle);
        expect(step.cellIndex, 18);
        expect(step.digit, 2);
        expect(session.solution.valueAt(step.cellIndex), 1);

        final hint = controller.useHint();

        expect(hint, isNotNull);
        expect(hint!.cellIndex, firstEmptyIndex(session));
        expect(hint.technique, isNull);
        expect(hint.digit, session.solution.valueAt(hint.cellIndex));
        expect(controller.state.session!.hintedCells, {hint.cellIndex});
        expect(controller.state.session!.hintsUsed, 1);
      },
    );

    test('completes the game when a hint fills the last empty cell', () async {
      final session = await startReadyGame();
      final target = firstEmptyIndex(session);

      for (var index = 0; index < BoardGeometry.cellCount; index++) {
        if (index == target) {
          continue;
        }
        final board = controller.state.session!.board;
        if (board.isGivenAt(index) || !board.isEmptyAt(index)) {
          continue;
        }
        expect(
          controller.enterDigit(index, session.solution.valueAt(index)),
          isTrue,
        );
      }

      final beforeHint = controller.state.session!;
      expect(beforeHint.board.emptyCellCount, 1);
      expect(beforeHint.board.isEmptyAt(target), isTrue);

      timer.advance(const Duration(seconds: 7));
      expect(controller.state.session!.elapsed, const Duration(seconds: 7));

      final hint = controller.useHint();

      expect(hint, isNotNull);
      expect(hint!.cellIndex, target);
      expect(hint.digit, session.solution.valueAt(target));

      final state = controller.state;
      expect(state.status, GameStatus.completed);
      expect(state.session!.board.isComplete, isTrue);
      expect(state.session!.board.valueAt(target), hint.digit);
      expect(state.session!.hintsUsed, 1);
      expect(state.session!.hintedCells, {target});
      expect(state.session!.elapsed, const Duration(seconds: 7));
      expect(timer.isRunning, isFalse);
      expect(state.canUndo, isFalse);
      expect(state.canRedo, isFalse);
    });

    test(
      'clearing a hinted cell removes its marker and undo restores it',
      () async {
        await startReadyGame();

        final hint = controller.useHint()!;
        expect(controller.state.session!.hintedCells, contains(hint.cellIndex));

        expect(controller.enterDigit(hint.cellIndex, hint.digit), isFalse);
        expect(controller.state.session!.hintedCells, contains(hint.cellIndex));

        expect(controller.clearCell(hint.cellIndex), isTrue);
        final cleared = controller.state.session!;
        expect(cleared.board.isEmptyAt(hint.cellIndex), isTrue);
        expect(cleared.hintedCells, isEmpty);
        expect(cleared.hintsUsed, 1);

        expect(controller.undo(), isTrue);
        final undone = controller.state.session!;
        expect(undone.board.valueAt(hint.cellIndex), hint.digit);
        expect(undone.hintedCells, contains(hint.cellIndex));
        expect(undone.hintsUsed, 1);

        expect(controller.redo(), isTrue);
        final redone = controller.state.session!;
        expect(redone.board.isEmptyAt(hint.cellIndex), isTrue);
        expect(redone.hintedCells, isEmpty);
        expect(redone.hintsUsed, 1);
      },
    );

    test(
      'changing a hinted cell manually removes its marker and undo restores it',
      () async {
        await startReadyGame();

        final hint = controller.useHint()!;
        expect(controller.state.session!.hintedCells, {hint.cellIndex});

        final otherIndex = firstEmptyIndex(controller.state.session!);
        expect(otherIndex, isNot(hint.cellIndex));
        expect(
          controller.enterDigit(
            otherIndex,
            controller.state.session!.solution.valueAt(otherIndex),
          ),
          isTrue,
        );
        expect(controller.state.session!.hintedCells, contains(hint.cellIndex));

        final wrong = hint.digit == 1 ? 2 : 1;
        expect(controller.enterDigit(hint.cellIndex, wrong), isTrue);

        final changed = controller.state.session!;
        expect(changed.board.valueAt(hint.cellIndex), wrong);
        expect(changed.hintedCells, isEmpty);
        expect(changed.hintsUsed, 1);
        expect(changed.mistakes, 1);

        expect(controller.undo(), isTrue);
        final undone = controller.state.session!;
        expect(undone.board.valueAt(hint.cellIndex), hint.digit);
        expect(undone.hintedCells, contains(hint.cellIndex));
        expect(undone.hintsUsed, 1);
        expect(undone.mistakes, 1);

        expect(controller.redo(), isTrue);
        final redone = controller.state.session!;
        expect(redone.board.valueAt(hint.cellIndex), wrong);
        expect(redone.hintedCells, isEmpty);
        expect(redone.hintsUsed, 1);
        expect(redone.mistakes, 1);
      },
    );

    test('auto notes replaces notes from the current board', () async {
      final session = await startReadyGame();
      final index = firstEmptyIndex(session);
      final correct = session.solution.valueAt(index);
      final extra = correct == 1 ? 2 : 1;
      expect(controller.toggleNote(index, correct), isTrue);
      expect(controller.toggleNote(index, extra), isTrue);
      expect(controller.enterDigit(index, correct), isTrue);

      final before = controller.state.session!;
      final expectedNotes = const CandidateCalculator().candidateMasks(
        before.board,
      );
      expect(before.notes, isNot(equals(expectedNotes)));

      expect(controller.applyAutoNotes(), isTrue);

      final updated = controller.state.session!;
      expect(updated.notes, expectedNotes);
      expect(updated.hintsUsed, 0);
      expect(updated.mistakes, 0);
      expect(controller.applyAutoNotes(), isFalse);

      expect(controller.undo(), isTrue);
      expect(controller.state.session!.notes, before.notes);
    });

    test('caps history at 200 states', () async {
      final session = await startReadyGame();
      final index = firstEmptyIndex(session);

      for (var step = 0; step < 250; step++) {
        final digit = step.isEven ? 1 : 2;
        expect(controller.enterDigit(index, digit), isTrue);
      }

      var undoCount = 0;
      while (controller.undo()) {
        undoCount += 1;
      }
      expect(undoCount, GameController.historyLimit - 1);
      expect(controller.state.canUndo, isFalse);

      var redoCount = 0;
      while (controller.redo()) {
        redoCount += 1;
      }
      expect(redoCount, GameController.historyLimit - 1);
      expect(controller.state.canRedo, isFalse);
    });
  });
}
