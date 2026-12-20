import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/board_codec.dart';
import 'package:logic9/domain/sudoku/solver.dart';
import 'package:logic9/domain/sudoku/validator.dart';

import '../../fixtures/sudoku_puzzles.dart';

void main() {
  group('SudokuSolver', () {
    const solver = SudokuSolver();
    const validator = SudokuValidator();

    test('solves a known puzzle with a unique solution', () {
      final board = classicPuzzleBoard();

      final result = solver.solve(board);

      expect(result, isA<UniqueSolutionResult>());
      expect(result.status, SolutionStatus.uniqueSolution);
      expect(result.solution, isNotNull);
      expect(BoardCodec.encodeBoard(result.solution!), classicSolution);
      expect(validator.validate(result.solution!).isSolved, isTrue);
    });

    test('preserves the original givens in the solution', () {
      final board = classicPuzzleBoard();

      final solution = solver.solve(board).solution!;

      expect(solution.givenCount, board.givenCount);
      for (var index = 0; index < board.values.length; index++) {
        if (board.isGivenAt(index)) {
          expect(solution.isGivenAt(index), isTrue);
          expect(solution.valueAt(index), board.valueAt(index));
        } else {
          expect(solution.isGivenAt(index), isFalse);
        }
      }
    });

    test('does not let the given flags limit the search', () {
      final puzzleValues = BoardCodec.decode(classicPuzzle);
      final board = SudokuBoard.fromValues(puzzleValues);

      final result = solver.solve(board);

      expect(result, isA<UniqueSolutionResult>());
      expect(BoardCodec.encodeBoard(result.solution!), classicSolution);
      expect(result.solution!.givenCount, 0);
    });

    test('reports multiple solutions for an empty board', () {
      final result = solver.solve(SudokuBoard.empty());

      expect(result, isA<MultipleSolutionsResult>());
      expect(result.status, SolutionStatus.multipleSolutions);
      expect(result.solution, isNull);
    });

    test('reports multiple solutions for a board with one given', () {
      final result = solver.solve(multipleSolutionBoard());

      expect(result, isA<MultipleSolutionsResult>());
      expect(result.status, SolutionStatus.multipleSolutions);
      expect(result.solution, isNull);
    });

    test(
      'reports no solution for a board with an empty cell that has no candidates',
      () {
        final result = solver.solve(noSolutionBoard());

        expect(result, isA<NoSolutionResult>());
        expect(result.status, SolutionStatus.noSolution);
        expect(result.solution, isNull);
      },
    );

    test('rejects a board containing duplicate values', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      values[8] = 5;

      final result = solver.solve(SudokuBoard.fromValues(values));

      expect(result, isA<NoSolutionResult>());
      expect(result.status, SolutionStatus.noSolution);
      expect(result.solution, isNull);
    });

    test('treats an already solved board as its own unique solution', () {
      final board = classicSolutionBoard();

      final result = solver.solve(board);

      expect(result, isA<UniqueSolutionResult>());
      expect(result.status, SolutionStatus.uniqueSolution);
      expect(result.solution, equals(board));
    });

    test('rejects a complete board containing a duplicate', () {
      final values = List<int>.of(classicSolutionBoard().values);
      values[1] = values[0];

      final result = solver.solve(SudokuBoard.fromValues(values));

      expect(result, isA<NoSolutionResult>());
      expect(result.status, SolutionStatus.noSolution);
      expect(result.solution, isNull);
    });

    test('counts a unique solution', () {
      expect(solver.countSolutions(classicPuzzleBoard()), 1);
      expect(solver.countSolutions(classicPuzzleBoard(), limit: 1), 1);
      expect(solver.countSolutions(classicPuzzleBoard(), limit: 2), 1);
      expect(solver.countSolutions(classicPuzzleBoard(), limit: 100), 1);
    });

    test('counts multiple solutions up to the requested limit', () {
      expect(solver.countSolutions(multipleSolutionBoard(), limit: 1), 1);
      expect(solver.countSolutions(multipleSolutionBoard(), limit: 2), 2);
      expect(solver.countSolutions(SudokuBoard.empty(), limit: 1), 1);
      expect(solver.countSolutions(SudokuBoard.empty(), limit: 2), 2);
    });

    test('stops counting at the limit even when more solutions exist', () {
      expect(solver.countSolutions(SudokuBoard.empty(), limit: 3), 3);
      expect(solver.countSolutions(SudokuBoard.empty(), limit: 5), 5);
    });

    test('returns zero solutions for an invalid board', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      values[8] = 5;

      expect(solver.countSolutions(SudokuBoard.fromValues(values)), 0);
      expect(solver.countSolutions(noSolutionBoard()), 0);
    });

    test('returns one solution for an already solved board', () {
      expect(solver.countSolutions(classicSolutionBoard()), 1);
      expect(solver.countSolutions(classicSolutionBoard(), limit: 1), 1);
    });

    test('rejects a non-positive solution limit', () {
      final board = classicPuzzleBoard();

      expect(() => solver.countSolutions(board, limit: 0), throwsArgumentError);
      expect(
        () => solver.countSolutions(board, limit: -1),
        throwsArgumentError,
      );
    });

    test('produces deterministic results across runs', () {
      final first = solver.solve(classicPuzzleBoard());
      final second = solver.solve(classicPuzzleBoard());

      expect(first.status, second.status);
      expect(first.solution, equals(second.solution));
      expect(
        solver.countSolutions(classicPuzzleBoard(), limit: 2),
        solver.countSolutions(classicPuzzleBoard(), limit: 2),
      );
    });

    test('does not mutate the input board when solving', () {
      final board = classicPuzzleBoard();
      final valuesBefore = List<int>.of(board.values);
      final givensBefore = List<bool>.of(board.givens);

      solver.solve(board);

      expect(board.values, valuesBefore);
      expect(board.givens, givensBefore);
    });

    test('does not mutate the input board when counting solutions', () {
      final board = multipleSolutionBoard();
      final valuesBefore = List<int>.of(board.values);
      final givensBefore = List<bool>.of(board.givens);

      solver.countSolutions(board, limit: 2);

      expect(board.values, valuesBefore);
      expect(board.givens, givensBefore);
    });

    test('does not share mutable state between solver calls', () {
      final uniqueSolution = solver.solve(classicPuzzleBoard());
      solver.solve(SudokuBoard.empty());
      solver.solve(noSolutionBoard());

      final repeated = solver.solve(classicPuzzleBoard());

      expect(repeated.status, uniqueSolution.status);
      expect(repeated.solution, equals(uniqueSolution.solution));
    });

    test('maps each result type to the matching status', () {
      expect(const NoSolutionResult().status, SolutionStatus.noSolution);
      expect(
        const MultipleSolutionsResult().status,
        SolutionStatus.multipleSolutions,
      );
      final unique = solver.solve(classicPuzzleBoard());
      expect(unique.status, SolutionStatus.uniqueSolution);
      expect(unique.solution, isA<SudokuBoard>());
    });
  });
}
