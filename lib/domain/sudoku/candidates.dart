import 'board.dart';
import 'board_geometry.dart';
import 'digit_mask.dart';

class CandidateCalculator {
  const CandidateCalculator();

  int maskFor(SudokuBoard board, int index) {
    if (board.valueAt(index) != 0) {
      return DigitMask.none;
    }

    final rowMask = _usedMask(
      board,
      BoardGeometry.rows[BoardGeometry.rowOf(index)],
    );
    final columnMask = _usedMask(
      board,
      BoardGeometry.columns[BoardGeometry.columnOf(index)],
    );
    final boxMask = _usedMask(
      board,
      BoardGeometry.boxes[BoardGeometry.boxOf(index)],
    );

    return DigitMask.all & ~(rowMask | columnMask | boxMask);
  }

  List<int> candidatesFor(SudokuBoard board, int index) {
    return DigitMask.toDigits(maskFor(board, index));
  }

  List<int> candidateMasks(SudokuBoard board) {
    final rowMasks = List<int>.filled(BoardGeometry.size, 0);
    final columnMasks = List<int>.filled(BoardGeometry.size, 0);
    final boxMasks = List<int>.filled(BoardGeometry.size, 0);

    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      final value = board.valueAt(index);
      if (value == 0) {
        continue;
      }
      final bit = DigitMask.forDigit(value);
      rowMasks[BoardGeometry.rowOf(index)] |= bit;
      columnMasks[BoardGeometry.columnOf(index)] |= bit;
      boxMasks[BoardGeometry.boxOf(index)] |= bit;
    }

    final masks = List<int>.generate(BoardGeometry.cellCount, (index) {
      if (board.valueAt(index) != 0) {
        return DigitMask.none;
      }
      final row = BoardGeometry.rowOf(index);
      final column = BoardGeometry.columnOf(index);
      final box = BoardGeometry.boxOf(index);
      return DigitMask.all &
          ~(rowMasks[row] | columnMasks[column] | boxMasks[box]);
    });

    return List<int>.unmodifiable(masks);
  }

  int _usedMask(SudokuBoard board, List<int> cells) {
    var mask = 0;
    for (final index in cells) {
      final value = board.valueAt(index);
      if (value != 0) {
        mask |= DigitMask.forDigit(value);
      }
    }
    return mask;
  }
}
