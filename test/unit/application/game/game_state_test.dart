import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/application/game/game_state.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/digit_mask.dart';

import '../../../fixtures/sudoku_puzzles.dart';

void main() {
  group('GameState', () {
    test('starts idle with no session or history', () {
      final state = GameState.idle();

      expect(state.status, GameStatus.idle);
      expect(state.session, isNull);
      expect(state.lastGenerationError, isNull);
      expect(state.canUndo, isFalse);
      expect(state.canRedo, isFalse);
      expect(state.isGenerating, isFalse);
      expect(state.hasSession, isFalse);
    });
  });

  group('GameSession', () {
    late SudokuBoard puzzle;
    late SudokuBoard solution;

    setUp(() {
      puzzle = classicPuzzleBoard();
      solution = classicSolutionBoard();
    });

    GameSession session({
      SudokuBoard? board,
      SudokuBoard? solutionBoard,
      Iterable<int>? notes,
      Iterable<int>? hintedCells,
      Duration elapsed = Duration.zero,
      int mistakes = 0,
      int hintsUsed = 0,
    }) {
      return GameSession(
        id: 'session-1',
        board: board ?? puzzle,
        solution: solutionBoard ?? solution,
        difficulty: DifficultyLevel.easy,
        seed: 1,
        generatorVersion: 1,
        classifierVersion: 1,
        notes: notes,
        hintedCells: hintedCells,
        elapsed: elapsed,
        mistakes: mistakes,
        hintsUsed: hintsUsed,
      );
    }

    test('normalizes default notes and hinted cells', () {
      final value = session();

      expect(value.notes, hasLength(81));
      expect(value.notes, everyElement(DigitMask.none));
      expect(value.hintedCells, isEmpty);
      expect(value.elapsed, Duration.zero);
      expect(value.mistakes, 0);
      expect(value.hintsUsed, 0);
    });

    test('exposes note masks without allowing mutation', () {
      final notes = List<int>.filled(81, DigitMask.none);
      notes[2] = DigitMask.forDigit(1) | DigitMask.forDigit(4);
      final value = session(notes: notes, hintedCells: [2]);

      expect(value.noteMaskAt(2), notes[2]);
      expect(value.hasNote(2, 1), isTrue);
      expect(value.hasNote(2, 4), isTrue);
      expect(value.hasNote(2, 2), isFalse);
      expect(value.hintedCells, {2});
      expect(() => value.notes[0] = 1, throwsUnsupportedError);
      expect(() => value.hintedCells.add(3), throwsUnsupportedError);
    });

    test('builds the initial puzzle from givens only', () {
      final board = puzzle.withValue(2, 4);
      final value = session(board: board);

      expect(value.board.valueAt(2), 4);
      expect(value.puzzle.valueAt(2), 0);
      expect(value.puzzle.givenCount, puzzle.givenCount);
      expect(value.puzzle.givens, puzzle.givens);
    });

    test('copyWith preserves fields that are not replaced', () {
      final original = session(
        elapsed: const Duration(seconds: 3),
        mistakes: 2,
      );
      final updated = original.copyWith(
        elapsed: const Duration(seconds: 8),
        hintsUsed: 1,
      );

      expect(updated.id, original.id);
      expect(updated.board, same(original.board));
      expect(updated.solution, same(original.solution));
      expect(updated.difficulty, original.difficulty);
      expect(updated.seed, original.seed);
      expect(updated.generatorVersion, original.generatorVersion);
      expect(updated.classifierVersion, original.classifierVersion);
      expect(updated.notes, original.notes);
      expect(updated.hintedCells, original.hintedCells);
      expect(updated.elapsed, const Duration(seconds: 8));
      expect(updated.mistakes, 2);
      expect(updated.hintsUsed, 1);
    });

    test('rejects a note array with the wrong length', () {
      expect(
        () => session(notes: List<int>.filled(80, 0)),
        throwsArgumentError,
      );
    });

    test('rejects note masks outside digits 1 through 9', () {
      final notes = List<int>.filled(81, DigitMask.none);
      notes[0] = 0x200;

      expect(() => session(notes: notes), throwsArgumentError);
    });

    test('rejects an out-of-range hinted cell', () {
      expect(() => session(hintedCells: [81]), throwsRangeError);
    });

    test('rejects an empty id', () {
      expect(
        () => GameSession(
          id: '',
          board: puzzle,
          solution: solution,
          difficulty: DifficultyLevel.easy,
          seed: 1,
          generatorVersion: 1,
          classifierVersion: 1,
        ),
        throwsArgumentError,
      );
    });

    test('rejects an incomplete solution', () {
      expect(
        () => session(solutionBoard: SudokuBoard.empty()),
        throwsArgumentError,
      );
    });

    test('rejects negative counters and elapsed time', () {
      expect(
        () => session(elapsed: const Duration(seconds: -1)),
        throwsArgumentError,
      );
      expect(() => session(mistakes: -1), throwsArgumentError);
      expect(() => session(hintsUsed: -1), throwsArgumentError);
    });
  });
}
