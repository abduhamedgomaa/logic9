import 'board_geometry.dart';

class SudokuBoard {
  SudokuBoard._(this._values, this._givens);

  factory SudokuBoard.empty() {
    return SudokuBoard._(
      List<int>.unmodifiable(List<int>.filled(BoardGeometry.cellCount, 0)),
      List<bool>.unmodifiable(
        List<bool>.filled(BoardGeometry.cellCount, false),
      ),
    );
  }

  factory SudokuBoard.fromValues(
    Iterable<int> values, {
    Iterable<bool>? givens,
  }) {
    final valueList = List<int>.of(values);
    if (valueList.length != BoardGeometry.cellCount) {
      throw ArgumentError.value(
        valueList.length,
        'values',
        'A board must contain exactly ${BoardGeometry.cellCount} cells.',
      );
    }

    for (var index = 0; index < valueList.length; index++) {
      final value = valueList[index];
      if (value < 0 || value > 9) {
        throw ArgumentError.value(
          value,
          'values[$index]',
          'A cell value must be between 0 and 9.',
        );
      }
    }

    final givenList = givens == null
        ? List<bool>.filled(BoardGeometry.cellCount, false)
        : List<bool>.of(givens);
    if (givenList.length != BoardGeometry.cellCount) {
      throw ArgumentError.value(
        givenList.length,
        'givens',
        'A board must contain exactly ${BoardGeometry.cellCount} givens.',
      );
    }

    for (var index = 0; index < givenList.length; index++) {
      if (givenList[index] && valueList[index] == 0) {
        throw ArgumentError.value(
          index,
          'givens[$index]',
          'A given cell must have a non-zero value.',
        );
      }
    }

    return SudokuBoard._(
      List<int>.unmodifiable(valueList),
      List<bool>.unmodifiable(givenList),
    );
  }

  factory SudokuBoard.fromPuzzle(Iterable<int> values) {
    final valueList = List<int>.of(values);
    return SudokuBoard.fromValues(
      valueList,
      givens: valueList.map((value) => value != 0),
    );
  }

  final List<int> _values;
  final List<bool> _givens;

  List<int> get values => _values;

  List<bool> get givens => _givens;

  int get givenCount {
    var count = 0;
    for (final isGiven in _givens) {
      if (isGiven) {
        count++;
      }
    }
    return count;
  }

  int get emptyCellCount {
    var count = 0;
    for (final value in _values) {
      if (value == 0) {
        count++;
      }
    }
    return count;
  }

  int get filledCellCount => BoardGeometry.cellCount - emptyCellCount;

  bool get isComplete => emptyCellCount == 0;

  int valueAt(int index) {
    _checkIndex(index);
    return _values[index];
  }

  bool isGivenAt(int index) {
    _checkIndex(index);
    return _givens[index];
  }

  bool isEmptyAt(int index) {
    _checkIndex(index);
    return _values[index] == 0;
  }

  int givenValueAt(int index) {
    return isGivenAt(index) ? valueAt(index) : 0;
  }

  int playerValueAt(int index) {
    return isGivenAt(index) ? 0 : valueAt(index);
  }

  SudokuBoard withValue(int index, int digit) {
    _checkIndex(index);
    if (digit < 0 || digit > 9) {
      throw ArgumentError.value(
        digit,
        'digit',
        'A cell value must be between 0 and 9.',
      );
    }
    if (_givens[index]) {
      throw StateError('Cannot modify the given cell at index $index.');
    }
    if (_values[index] == digit) {
      return this;
    }

    final nextValues = List<int>.of(_values);
    nextValues[index] = digit;
    return SudokuBoard._(List<int>.unmodifiable(nextValues), _givens);
  }

  SudokuBoard withValueAt(int row, int column, int digit) {
    return withValue(BoardGeometry.indexOf(row, column), digit);
  }

  SudokuBoard clearCell(int index) {
    return withValue(index, 0);
  }

  static void _checkIndex(int index) {
    RangeError.checkValueInInterval(
      index,
      0,
      BoardGeometry.cellCount - 1,
      'index',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SudokuBoard &&
        _listEquals(_values, other._values) &&
        _listEquals(_givens, other._givens);
  }

  @override
  int get hashCode {
    return Object.hash(Object.hashAll(_values), Object.hashAll(_givens));
  }

  @override
  String toString() {
    return 'SudokuBoard(givens: $givenCount, empty: $emptyCellCount)';
  }
}

bool _listEquals<T>(List<T> first, List<T> second) {
  if (identical(first, second)) {
    return true;
  }
  if (first.length != second.length) {
    return false;
  }
  for (var index = 0; index < first.length; index++) {
    if (first[index] != second[index]) {
      return false;
    }
  }
  return true;
}
