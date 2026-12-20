import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/features/game/presentation/game_celebration.dart';

import '../../../fixtures/sudoku_puzzles.dart';

SudokuBoard _boardWithCell(int index, int value) {
  final values = List<int>.of(classicSolutionBoard().values);
  values[index] = value;
  return SudokuBoard.fromValues(values, givens: values.map((v) => v != 0));
}

void main() {
  final solution = classicSolutionBoard();

  group('detectNewlyCompletedUnits', () {
    test('returns nothing when the board did not change', () {
      final board = _boardWithCell(0, 0);

      final flashes = detectNewlyCompletedUnits(
        previous: board,
        current: board,
        solution: solution,
      );

      expect(flashes, isEmpty);
    });

    test('detects row, column, and box completed by one correct move', () {
      final previous = _boardWithCell(0, 0);
      final current = _boardWithCell(0, solution.valueAt(0));

      final flashes = detectNewlyCompletedUnits(
        previous: previous,
        current: current,
        solution: solution,
      );

      expect(flashes.map((flash) => flash.key).toSet(), <String>{
        'row-0',
        'column-0',
        'box-0',
      });
      for (final flash in flashes) {
        expect(flash.cells, contains(0));
      }
    });

    test('does not flash units filled with incorrect values', () {
      final previous = _boardWithCell(0, 0);
      final current = _boardWithCell(0, 1);

      final flashes = detectNewlyCompletedUnits(
        previous: previous,
        current: current,
        solution: solution,
      );

      expect(flashes, isEmpty);
    });

    test('does not repeat a flash for an unchanged completed board', () {
      final previous = _boardWithCell(0, 0);
      final current = _boardWithCell(0, solution.valueAt(0));

      final first = detectNewlyCompletedUnits(
        previous: previous,
        current: current,
        solution: solution,
      );
      final second = detectNewlyCompletedUnits(
        previous: current,
        current: current,
        solution: solution,
      );

      expect(first, hasLength(3));
      expect(second, isEmpty);
    });
  });
}
