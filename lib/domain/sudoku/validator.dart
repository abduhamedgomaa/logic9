import 'board.dart';
import 'board_geometry.dart';
import 'digit_mask.dart';

final class SudokuConflict {
  SudokuConflict({
    required this.unitType,
    required this.unitIndex,
    required this.digit,
    required Iterable<int> cellIndexes,
  }) : cellIndexes = List<int>.unmodifiable(cellIndexes);

  final UnitType unitType;
  final int unitIndex;
  final int digit;
  final List<int> cellIndexes;
}

final class BoardValidation {
  BoardValidation({
    required Iterable<SudokuConflict> conflicts,
    required this.isComplete,
  }) : conflicts = List<SudokuConflict>.unmodifiable(conflicts);

  final List<SudokuConflict> conflicts;
  final bool isComplete;

  bool get isValid => conflicts.isEmpty;

  bool get isSolved => isValid && isComplete;

  Set<int> get conflictedCellIndexes {
    return Set<int>.unmodifiable(
      conflicts.expand((conflict) => conflict.cellIndexes),
    );
  }
}

class SudokuValidator {
  const SudokuValidator();

  BoardValidation validate(SudokuBoard board) {
    final conflicts = <SudokuConflict>[];

    for (final unit in BoardGeometry.units) {
      final positions = List<List<int>>.generate(10, (_) => <int>[]);
      for (final index in unit.cells) {
        final value = board.valueAt(index);
        if (value != 0) {
          positions[value].add(index);
        }
      }

      for (var digit = 1; digit <= 9; digit++) {
        final cells = positions[digit];
        if (cells.length > 1) {
          conflicts.add(
            SudokuConflict(
              unitType: unit.type,
              unitIndex: unit.index,
              digit: digit,
              cellIndexes: cells,
            ),
          );
        }
      }
    }

    return BoardValidation(conflicts: conflicts, isComplete: board.isComplete);
  }

  bool isPlacementValid(SudokuBoard board, int index, int digit) {
    return conflictForPlacement(board, index, digit) == null;
  }

  SudokuConflict? conflictForPlacement(
    SudokuBoard board,
    int index,
    int digit,
  ) {
    final row = BoardGeometry.rowOf(index);
    final column = BoardGeometry.columnOf(index);
    final box = BoardGeometry.boxOf(index);
    RangeError.checkValueInInterval(
      digit,
      DigitMask.minDigit,
      DigitMask.maxDigit,
      'digit',
    );

    for (final peer in BoardGeometry.peers[index]) {
      if (board.valueAt(peer) != digit) {
        continue;
      }

      if (BoardGeometry.rowOf(peer) == row) {
        return SudokuConflict(
          unitType: UnitType.row,
          unitIndex: row,
          digit: digit,
          cellIndexes: [index, peer],
        );
      }
      if (BoardGeometry.columnOf(peer) == column) {
        return SudokuConflict(
          unitType: UnitType.column,
          unitIndex: column,
          digit: digit,
          cellIndexes: [index, peer],
        );
      }
      return SudokuConflict(
        unitType: UnitType.box,
        unitIndex: box,
        digit: digit,
        cellIndexes: [index, peer],
      );
    }

    return null;
  }
}
