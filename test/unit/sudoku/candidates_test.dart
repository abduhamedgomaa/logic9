import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/board_geometry.dart';
import 'package:logic9/domain/sudoku/candidates.dart';
import 'package:logic9/domain/sudoku/digit_mask.dart';

import '../../fixtures/sudoku_puzzles.dart';

List<int> referenceCandidates(SudokuBoard board, int index) {
  if (board.valueAt(index) != 0) {
    return const [];
  }

  final used = <int>{};
  for (final peer in BoardGeometry.peers[index]) {
    final value = board.valueAt(peer);
    if (value != 0) {
      used.add(value);
    }
  }

  return [
    for (var digit = 1; digit <= 9; digit++)
      if (!used.contains(digit)) digit,
  ];
}

void main() {
  group('CandidateCalculator', () {
    const calculator = CandidateCalculator();

    test('returns all digits for every cell on an empty board', () {
      final board = SudokuBoard.empty();

      for (var index = 0; index < BoardGeometry.cellCount; index++) {
        expect(calculator.maskFor(board, index), DigitMask.all);
        expect(calculator.candidatesFor(board, index), [
          1,
          2,
          3,
          4,
          5,
          6,
          7,
          8,
          9,
        ]);
      }
    });

    test('returns no candidates for filled cells', () {
      final board = SudokuBoard.empty().withValue(0, 5);

      expect(calculator.maskFor(board, 0), 0);
      expect(calculator.candidatesFor(board, 0), isEmpty);
    });

    test('excludes digits from the row, column, and box', () {
      final values = List<int>.filled(81, 0);
      values[1] = 1;
      values[9] = 2;
      values[10] = 3;
      final board = SudokuBoard.fromValues(values);

      expect(calculator.candidatesFor(board, 0), [4, 5, 6, 7, 8, 9]);
    });

    test('returns no candidates when peers contain all digits', () {
      final board = noSolutionBoard();

      expect(calculator.maskFor(board, 0), 0);
      expect(calculator.candidatesFor(board, 0), isEmpty);
    });

    test('matches a reference implementation for a known puzzle', () {
      final board = classicPuzzleBoard();

      for (var index = 0; index < BoardGeometry.cellCount; index++) {
        expect(
          calculator.candidatesFor(board, index),
          referenceCandidates(board, index),
          reason: 'Candidates differ at index $index',
        );
      }
    });

    test('returns consistent masks and digit lists', () {
      final board = classicPuzzleBoard();
      final masks = calculator.candidateMasks(board);

      expect(masks, hasLength(81));
      for (var index = 0; index < BoardGeometry.cellCount; index++) {
        expect(
          calculator.maskFor(board, index),
          masks[index],
          reason: 'Mask mismatch at index $index',
        );
        expect(
          calculator.candidatesFor(board, index),
          DigitMask.toDigits(masks[index]),
          reason: 'Candidate list mismatch at index $index',
        );
      }
    });

    test('computes candidates even when the board contains duplicates', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      values[1] = 5;
      final board = SudokuBoard.fromValues(values);

      for (var index = 0; index < BoardGeometry.cellCount; index++) {
        expect(
          calculator.candidatesFor(board, index),
          referenceCandidates(board, index),
          reason: 'Duplicate board candidates differ at index $index',
        );
      }
    });

    test('rejects an invalid cell index', () {
      final board = SudokuBoard.empty();
      expect(() => calculator.maskFor(board, -1), throwsRangeError);
      expect(() => calculator.maskFor(board, 81), throwsRangeError);
      expect(() => calculator.candidatesFor(board, 81), throwsRangeError);
    });

    test('returns an unmodifiable mask collection', () {
      final masks = calculator.candidateMasks(SudokuBoard.empty());
      expect(() => masks[0] = 0, throwsUnsupportedError);
    });

    test('returns an unmodifiable candidate list', () {
      final candidates = calculator.candidatesFor(SudokuBoard.empty(), 0);
      expect(() => candidates[0] = 1, throwsUnsupportedError);
    });
  });
}
