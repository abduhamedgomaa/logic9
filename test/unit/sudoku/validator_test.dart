import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/board_geometry.dart';
import 'package:logic9/domain/sudoku/validator.dart';

import '../../fixtures/sudoku_puzzles.dart';

void main() {
  group('SudokuValidator', () {
    const validator = SudokuValidator();

    test('accepts an empty board without treating it as solved', () {
      final result = validator.validate(SudokuBoard.empty());

      expect(result.isValid, isTrue);
      expect(result.isComplete, isFalse);
      expect(result.isSolved, isFalse);
      expect(result.conflicts, isEmpty);
    });

    test('accepts a valid incomplete puzzle', () {
      final result = validator.validate(classicPuzzleBoard());

      expect(result.isValid, isTrue);
      expect(result.isComplete, isFalse);
      expect(result.isSolved, isFalse);
      expect(result.conflicts, isEmpty);
    });

    test('detects a duplicate in a row', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      values[8] = 5;

      final result = validator.validate(SudokuBoard.fromValues(values));

      expect(result.isValid, isFalse);
      expect(result.isSolved, isFalse);
      expect(result.conflicts, hasLength(1));
      final conflict = result.conflicts.single;
      expect(conflict.unitType, UnitType.row);
      expect(conflict.unitIndex, 0);
      expect(conflict.digit, 5);
      expect(conflict.cellIndexes, [0, 8]);
    });

    test('detects a duplicate in a column', () {
      final values = List<int>.filled(81, 0);
      values[0] = 4;
      values[9] = 4;

      final result = validator.validate(SudokuBoard.fromValues(values));

      expect(result.isValid, isFalse);
      expect(result.conflicts, hasLength(2));
      final columnConflict = result.conflicts.singleWhere(
        (conflict) => conflict.unitType == UnitType.column,
      );
      final boxConflict = result.conflicts.singleWhere(
        (conflict) => conflict.unitType == UnitType.box,
      );
      expect(columnConflict.unitIndex, 0);
      expect(columnConflict.digit, 4);
      expect(columnConflict.cellIndexes, [0, 9]);
      expect(boxConflict.unitIndex, 0);
      expect(boxConflict.digit, 4);
      expect(boxConflict.cellIndexes, [0, 9]);
    });

    test('detects a duplicate in a box', () {
      final values = List<int>.filled(81, 0);
      values[0] = 7;
      values[10] = 7;

      final result = validator.validate(SudokuBoard.fromValues(values));

      expect(result.isValid, isFalse);
      expect(result.conflicts, hasLength(1));
      final conflict = result.conflicts.single;
      expect(conflict.unitType, UnitType.box);
      expect(conflict.unitIndex, 0);
      expect(conflict.digit, 7);
      expect(conflict.cellIndexes, [0, 10]);
    });

    test('groups three duplicate cells into one conflict', () {
      final values = List<int>.filled(81, 0);
      values[0] = 9;
      values[3] = 9;
      values[6] = 9;

      final result = validator.validate(SudokuBoard.fromValues(values));

      expect(result.isValid, isFalse);
      expect(result.conflicts, hasLength(1));
      expect(result.conflicts.single.unitType, UnitType.row);
      expect(result.conflicts.single.cellIndexes, [0, 3, 6]);
    });

    test('reports all independent conflicts', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      values[8] = 5;
      values[9] = 6;
      values[18] = 6;

      final result = validator.validate(SudokuBoard.fromValues(values));

      expect(result.isValid, isFalse);
      expect(result.conflicts, hasLength(3));
      expect(
        result.conflicts.where((conflict) => conflict.digit == 5),
        hasLength(1),
      );
      final columnConflicts = result.conflicts.where(
        (conflict) => conflict.digit == 6,
      );
      expect(columnConflicts, hasLength(2));
      expect(
        columnConflicts.map((conflict) => conflict.unitType),
        containsAll([UnitType.column, UnitType.box]),
      );
      expect(result.conflictedCellIndexes, {0, 8, 9, 18});
    });

    test('accepts a complete valid solution', () {
      final result = validator.validate(classicSolutionBoard());

      expect(result.isValid, isTrue);
      expect(result.isComplete, isTrue);
      expect(result.isSolved, isTrue);
      expect(result.conflicts, isEmpty);
    });

    test('rejects a complete board with a duplicate', () {
      final values = List<int>.of(classicSolutionBoard().values);
      values[1] = values[0];

      final result = validator.validate(SudokuBoard.fromValues(values));

      expect(result.isValid, isFalse);
      expect(result.isComplete, isTrue);
      expect(result.isSolved, isFalse);
    });

    test('does not mutate the validated board', () {
      final board = classicPuzzleBoard();
      final before = SudokuBoard.fromValues(board.values, givens: board.givens);

      validator.validate(board);

      expect(board, equals(before));
    });

    test('validates a hypothetical placement against row, column, and box', () {
      final rowBoard = SudokuBoard.fromValues(List<int>.filled(81, 0)..[1] = 5);
      final columnBoard = SudokuBoard.fromValues(
        List<int>.filled(81, 0)..[9] = 5,
      );
      final boxBoard = SudokuBoard.fromValues(
        List<int>.filled(81, 0)..[10] = 5,
      );

      final rowConflict = validator.conflictForPlacement(rowBoard, 0, 5);
      final columnConflict = validator.conflictForPlacement(columnBoard, 0, 5);
      final boxConflict = validator.conflictForPlacement(boxBoard, 0, 5);

      expect(rowConflict?.unitType, UnitType.row);
      expect(rowConflict?.unitIndex, 0);
      expect(columnConflict?.unitType, UnitType.column);
      expect(columnConflict?.unitIndex, 0);
      expect(boxConflict?.unitType, UnitType.box);
      expect(boxConflict?.unitIndex, 0);
    });

    test('accepts a valid hypothetical placement', () {
      final board = SudokuBoard.empty();

      expect(validator.conflictForPlacement(board, 0, 5), isNull);
      expect(validator.isPlacementValid(board, 0, 5), isTrue);
    });

    test('ignores the target cell current value during placement checks', () {
      final board = SudokuBoard.fromValues(List<int>.filled(81, 0)..[0] = 1);

      expect(validator.conflictForPlacement(board, 0, 2), isNull);
    });

    test('rejects invalid placement arguments', () {
      final board = SudokuBoard.empty();

      expect(
        () => validator.conflictForPlacement(board, -1, 5),
        throwsRangeError,
      );
      expect(
        () => validator.conflictForPlacement(board, 0, 0),
        throwsRangeError,
      );
      expect(
        () => validator.conflictForPlacement(board, 0, 10),
        throwsRangeError,
      );
    });
  });
}
