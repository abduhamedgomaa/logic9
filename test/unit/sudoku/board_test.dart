import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';

void main() {
  group('SudokuBoard', () {
    test('creates an empty board', () {
      final board = SudokuBoard.empty();

      expect(board.values, everyElement(0));
      expect(board.givens, everyElement(isFalse));
      expect(board.emptyCellCount, 81);
      expect(board.filledCellCount, 0);
      expect(board.givenCount, 0);
      expect(board.isComplete, isFalse);
    });

    test(
      'creates a board from a puzzle and marks non-zero cells as givens',
      () {
        final values = List<int>.filled(81, 0);
        values[0] = 5;
        values[80] = 9;

        final board = SudokuBoard.fromPuzzle(values);

        expect(board.valueAt(0), 5);
        expect(board.isGivenAt(0), isTrue);
        expect(board.givenValueAt(0), 5);
        expect(board.playerValueAt(0), 0);
        expect(board.givenCount, 2);
        expect(board.emptyCellCount, 79);
      },
    );

    test('creates a board with explicit givens and player entries', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      values[1] = 3;
      final givens = List<bool>.filled(81, false);
      givens[0] = true;

      final board = SudokuBoard.fromValues(values, givens: givens);

      expect(board.givenValueAt(0), 5);
      expect(board.playerValueAt(0), 0);
      expect(board.playerValueAt(1), 3);
      expect(board.givenCount, 1);
    });

    test('returns a new board on valid value changes', () {
      final board = SudokuBoard.empty();
      final updated = board.withValue(0, 7);

      expect(identical(board, updated), isFalse);
      expect(updated.valueAt(0), 7);
      expect(board.valueAt(0), 0);
      expect(updated.emptyCellCount, 80);
    });

    test('returns the same board for a no-op value change', () {
      final board = SudokuBoard.empty();
      expect(identical(board.withValue(0, 0), board), isTrue);

      final filled = board.withValue(0, 5);
      expect(identical(filled.withValue(0, 5), filled), isTrue);
    });

    test('preserves givens when updating a player cell', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      final givens = List<bool>.filled(81, false)..[0] = true;
      final board = SudokuBoard.fromValues(values, givens: givens);

      final updated = board.withValue(1, 3);

      expect(updated.valueAt(0), 5);
      expect(updated.isGivenAt(0), isTrue);
      expect(updated.valueAt(1), 3);
      expect(updated.givenCount, 1);
    });

    test('updates values by row and column', () {
      final board = SudokuBoard.empty().withValueAt(4, 7, 6);
      expect(board.valueAt(43), 6);
      expect(board.valueAt(4 * 9 + 7), 6);
    });

    test('prevents changes to given cells', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      final board = SudokuBoard.fromPuzzle(values);

      expect(() => board.withValue(0, 6), throwsStateError);
      expect(() => board.clearCell(0), throwsStateError);
      expect(board.valueAt(0), 5);
    });

    test('clears player cells', () {
      final board = SudokuBoard.empty().withValue(0, 5).clearCell(0);
      expect(board.valueAt(0), 0);
    });

    test('exposes unmodifiable collections', () {
      final board = SudokuBoard.empty();

      expect(() => board.values[0] = 5, throwsUnsupportedError);
      expect(() => board.givens[0] = true, throwsUnsupportedError);
    });

    test('copies the source iterable', () {
      final source = List<int>.filled(81, 0)..[0] = 5;
      final board = SudokuBoard.fromValues(source);
      source[0] = 9;

      expect(board.valueAt(0), 5);
    });

    test('rejects invalid board dimensions and values', () {
      expect(
        () => SudokuBoard.fromValues(List<int>.filled(80, 0)),
        throwsArgumentError,
      );
      expect(
        () => SudokuBoard.fromValues(
          List<int>.filled(81, 0),
          givens: List<bool>.filled(80, false),
        ),
        throwsArgumentError,
      );
      expect(
        () => SudokuBoard.fromValues(List<int>.filled(81, 0)..[0] = -1),
        throwsArgumentError,
      );
      expect(
        () => SudokuBoard.fromValues(List<int>.filled(81, 0)..[0] = 10),
        throwsArgumentError,
      );
      expect(
        () => SudokuBoard.fromValues(
          List<int>.filled(81, 0),
          givens: List<bool>.filled(81, false)..[0] = true,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid indexes and value changes', () {
      final board = SudokuBoard.empty();

      expect(() => board.valueAt(-1), throwsRangeError);
      expect(() => board.valueAt(81), throwsRangeError);
      expect(() => board.isGivenAt(81), throwsRangeError);
      expect(() => board.isEmptyAt(-1), throwsRangeError);
      expect(() => board.withValue(81, 1), throwsRangeError);
      expect(() => board.withValue(0, 10), throwsArgumentError);
      expect(() => board.withValue(0, -1), throwsArgumentError);
      expect(() => board.withValueAt(9, 0, 1), throwsRangeError);
    });

    test('supports value equality and hashing', () {
      final first = SudokuBoard.empty().withValue(0, 5);
      final second = SudokuBoard.empty().withValue(0, 5);
      final different = SudokuBoard.empty().withValue(0, 6);

      expect(first, equals(second));
      expect(first.hashCode, second.hashCode);
      expect(first, isNot(equals(different)));
    });

    test('distinguishes boards that differ only by givens', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      final givens = List<bool>.filled(81, false)..[0] = true;

      final withGiven = SudokuBoard.fromValues(values, givens: givens);
      final withoutGiven = SudokuBoard.fromValues(values);

      expect(withGiven, isNot(equals(withoutGiven)));
    });

    test('reports completion based only on filled cells', () {
      final incomplete = SudokuBoard.empty().withValue(0, 1);
      final complete = SudokuBoard.fromValues(List<int>.filled(81, 1));

      expect(incomplete.isComplete, isFalse);
      expect(complete.isComplete, isTrue);
      expect(complete.filledCellCount, 81);
      expect(complete.emptyCellCount, 0);
    });
  });
}
