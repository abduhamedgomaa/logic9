import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/candidates.dart';
import 'package:logic9/domain/sudoku/digit_mask.dart';
import 'package:logic9/domain/sudoku/solver.dart';

import '../../fixtures/sudoku_puzzles.dart';

MrvChoice? independentChoice(SudokuBoard board) {
  final masks = const CandidateCalculator().candidateMasks(board);
  var bestIndex = -1;
  var bestCount = 10;

  for (var index = 0; index < 81; index++) {
    if (board.valueAt(index) != 0) {
      continue;
    }
    final count = DigitMask.count(masks[index]);
    if (count < bestCount) {
      bestIndex = index;
      bestCount = count;
    }
  }

  if (bestIndex == -1) {
    return null;
  }

  return MrvChoice(
    cellIndex: bestIndex,
    row: bestIndex ~/ 9,
    column: bestIndex % 9,
    box: (bestIndex ~/ 27) * 3 + (bestIndex % 9) ~/ 3,
    candidateMask: masks[bestIndex],
  );
}

void expectSameChoice(MrvChoice? actual, MrvChoice? expected) {
  if (actual == null || expected == null) {
    expect(actual, isNull);
    expect(expected, isNull);
    return;
  }
  expect(actual.cellIndex, expected.cellIndex);
  expect(actual.row, expected.row);
  expect(actual.column, expected.column);
  expect(actual.box, expected.box);
  expect(actual.candidateMask, expected.candidateMask);
  expect(actual.candidateCount, expected.candidateCount);
}

SudokuBoard boardWithValue(SudokuBoard board, int cell, int value) {
  final values = List<int>.of(board.values);
  values[cell] = value;
  return SudokuBoard.fromValues(values, givens: board.givens);
}

void main() {
  const solver = SudokuSolver();

  group('MRV selection', () {
    test('returns null for a solved board', () {
      expect(solver.selectNextCell(classicSolutionBoard()), isNull);
    });

    test('breaks a candidate-count tie with the lowest cell index', () {
      final choice = solver.selectNextCell(SudokuBoard.empty());

      expect(choice, isNotNull);
      expect(choice!.cellIndex, 0);
      expect(choice.candidateCount, 9);
      expect(choice.candidateMask, DigitMask.all);
    });

    test('selects the only single before larger candidate sets', () {
      final choice = solver.selectNextCell(classicPuzzleBoard());

      expect(choice, isNotNull);
      expect(choice!.cellIndex, 40);
      expect(choice.candidateCount, 1);
      expect(DigitMask.toDigits(choice.candidateMask), [5]);
    });

    test('reports a zero-candidate cell as a contradiction', () {
      final choice = solver.selectNextCell(noSolutionBoard());

      expect(choice, isNotNull);
      expect(choice!.cellIndex, 0);
      expect(choice.candidateCount, 0);
      expect(choice.candidateMask, DigitMask.none);
    });

    test('keeps coordinates consistent with the chosen cell index', () {
      final choice = solver.selectNextCell(classicPuzzleBoard())!;

      expect(choice.row, choice.cellIndex ~/ 9);
      expect(choice.column, choice.cellIndex % 9);
      expect(
        choice.box,
        (choice.cellIndex ~/ 27) * 3 + (choice.cellIndex % 9) ~/ 3,
      );
    });

    test('is stable across repeated calls', () {
      final board = hardXWingBoard();
      final first = solver.selectNextCell(board);

      for (var iteration = 0; iteration < 100; iteration++) {
        expectSameChoice(solver.selectNextCell(board), first);
      }
    });

    test('matches an independent MRV scan along the classic solution path', () {
      var board = classicPuzzleBoard();
      final solution = classicSolutionBoard();

      for (var step = 0; step < 81; step++) {
        final actual = solver.selectNextCell(board);
        final expected = independentChoice(board);
        expectSameChoice(actual, expected);
        if (actual == null) {
          break;
        }
        board = boardWithValue(
          board,
          actual.cellIndex,
          solution.valueAt(actual.cellIndex),
        );
      }

      expect(board.emptyCellCount, 0);
    });

    test('matches an independent MRV scan along the X-Wing solution path', () {
      var board = hardXWingBoard();
      final solution = solver.solve(board).solution!;

      for (var step = 0; step < 81; step++) {
        final actual = solver.selectNextCell(board);
        final expected = independentChoice(board);
        expectSameChoice(actual, expected);
        if (actual == null) {
          break;
        }
        board = boardWithValue(
          board,
          actual.cellIndex,
          solution.valueAt(actual.cellIndex),
        );
      }

      expect(board.emptyCellCount, 0);
    });
  });

  group('backtracking state safety', () {
    test('fails the first branch, restores state, and finds the solution', () {
      final board = backtrackingBoard();
      final valuesBefore = List<int>.of(board.values);
      final givensBefore = List<bool>.of(board.givens);

      final first = solver.selectNextCell(board)!;
      expect(first.cellIndex, 0);
      expect(DigitMask.toDigits(first.candidateMask), [3, 4]);

      final failedBranch = boardWithValue(board, first.cellIndex, 3);
      expect(solver.countSolutions(failedBranch, limit: 2), 0);

      final result = solver.solve(board);
      expect(result, isA<UniqueSolutionResult>());
      expect(result.solution!.valueAt(first.cellIndex), 4);

      expect(board.values, valuesBefore);
      expect(board.givens, givensBefore);
    });

    test('countSolutions recovers after the failed first branch', () {
      final board = backtrackingBoard();
      final first = solver.selectNextCell(board)!;
      final failedBranch = boardWithValue(board, first.cellIndex, 3);

      expect(solver.countSolutions(failedBranch, limit: 2), 0);
      expect(solver.countSolutions(board, limit: 1), 1);
      expect(solver.countSolutions(board, limit: 2), 1);
    });

    test('a failed search does not affect a later search', () {
      final board = backtrackingBoard();
      final first = solver.solve(board);

      solver.solve(noSolutionBoard());
      solver.solve(SudokuBoard.empty());
      final second = solver.solve(board);

      expect(second.status, first.status);
      expect(second.solution, equals(first.solution));
    });

    test('the failed branch is the first digit tried at the MRV cell', () {
      final board = backtrackingBoard();
      final first = solver.selectNextCell(board)!;
      final digits = DigitMask.toDigits(first.candidateMask);

      expect(digits, [3, 4]);
      expect(
        solver.countSolutions(
          boardWithValue(board, first.cellIndex, digits.first),
          limit: 2,
        ),
        0,
      );
      expect(
        solver.countSolutions(
          boardWithValue(board, first.cellIndex, digits.last),
          limit: 2,
        ),
        1,
      );
    });
  });
}
