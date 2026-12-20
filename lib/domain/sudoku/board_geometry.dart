enum UnitType { row, column, box }

class SudokuUnit {
  SudokuUnit({
    required this.type,
    required this.index,
    required Iterable<int> cells,
  }) : cells = List<int>.unmodifiable(cells);

  final UnitType type;
  final int index;
  final List<int> cells;
}

abstract final class BoardGeometry {
  static const int size = 9;
  static const int boxSize = 3;
  static const int cellCount = size * size;

  static final List<List<int>> rows = List<List<int>>.unmodifiable(
    List<List<int>>.generate(
      size,
      (row) => List<int>.unmodifiable(
        List<int>.generate(size, (column) => indexOf(row, column)),
      ),
    ),
  );

  static final List<List<int>> columns = List<List<int>>.unmodifiable(
    List<List<int>>.generate(
      size,
      (column) => List<int>.unmodifiable(
        List<int>.generate(size, (row) => indexOf(row, column)),
      ),
    ),
  );

  static final List<List<int>> boxes = List<List<int>>.unmodifiable(
    List<List<int>>.generate(size, (box) {
      final startRow = (box ~/ boxSize) * boxSize;
      final startColumn = (box % boxSize) * boxSize;
      return List<int>.unmodifiable([
        for (var row = startRow; row < startRow + boxSize; row++)
          for (
            var column = startColumn;
            column < startColumn + boxSize;
            column++
          )
            indexOf(row, column),
      ]);
    }),
  );

  static final List<SudokuUnit> units = List<SudokuUnit>.unmodifiable([
    for (var index = 0; index < size; index++)
      SudokuUnit(type: UnitType.row, index: index, cells: rows[index]),
    for (var index = 0; index < size; index++)
      SudokuUnit(type: UnitType.column, index: index, cells: columns[index]),
    for (var index = 0; index < size; index++)
      SudokuUnit(type: UnitType.box, index: index, cells: boxes[index]),
  ]);

  static final List<List<int>> peers = List<List<int>>.unmodifiable(
    List<List<int>>.generate(cellCount, (index) {
      final row = rowOf(index);
      final column = columnOf(index);
      final box = boxOf(index);
      final peerSet = <int>{...rows[row], ...columns[column], ...boxes[box]}
        ..remove(index);
      final sortedPeers = peerSet.toList()..sort();
      return List<int>.unmodifiable(sortedPeers);
    }),
  );

  static int indexOf(int row, int column) {
    RangeError.checkValueInInterval(row, 0, size - 1, 'row');
    RangeError.checkValueInInterval(column, 0, size - 1, 'column');
    return row * size + column;
  }

  static int rowOf(int index) {
    _checkIndex(index);
    return index ~/ size;
  }

  static int columnOf(int index) {
    _checkIndex(index);
    return index % size;
  }

  static int boxOf(int index) {
    _checkIndex(index);
    final row = index ~/ size;
    final column = index % size;
    return (row ~/ boxSize) * boxSize + (column ~/ boxSize);
  }

  static void _checkIndex(int index) {
    RangeError.checkValueInInterval(index, 0, cellCount - 1, 'index');
  }
}
