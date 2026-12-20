import '../../../domain/sudoku/board.dart';
import '../../../domain/sudoku/board_geometry.dart';

/// A 3×3 box, row, or column that just became complete and correct.
///
/// This is presentation data only. It is derived from the immutable board and
/// its solution, and never feeds back into gameplay rules.
final class UnitFlash {
  const UnitFlash({
    required this.type,
    required this.index,
    required this.cells,
  });

  final UnitType type;
  final int index;
  final List<int> cells;

  String get key => '${type.name}-$index';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UnitFlash && other.type == type && other.index == index;

  @override
  int get hashCode => Object.hash(type, index);
}

/// Detects units that changed from incomplete or incorrect to complete and
/// correct between two board snapshots.
///
/// The solution is the reference because the controller guarantees that the
/// session solution is a valid completed board. This helper does not decide
/// whether a move is allowed; that remains the controller's responsibility.
List<UnitFlash> detectNewlyCompletedUnits({
  required SudokuBoard previous,
  required SudokuBoard current,
  required SudokuBoard solution,
}) {
  if (previous == current) {
    return const <UnitFlash>[];
  }

  final flashes = <UnitFlash>[];
  for (final unit in BoardGeometry.units) {
    final wasComplete = _isCompleteAndCorrect(previous, unit.cells, solution);
    final isComplete = _isCompleteAndCorrect(current, unit.cells, solution);
    if (!wasComplete && isComplete) {
      flashes.add(
        UnitFlash(type: unit.type, index: unit.index, cells: unit.cells),
      );
    }
  }
  return List<UnitFlash>.unmodifiable(flashes);
}

bool _isCompleteAndCorrect(
  SudokuBoard board,
  List<int> cells,
  SudokuBoard solution,
) {
  for (final index in cells) {
    final value = board.valueAt(index);
    if (value == 0 || value != solution.valueAt(index)) {
      return false;
    }
  }
  return true;
}
