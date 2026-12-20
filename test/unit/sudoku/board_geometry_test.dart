import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board_geometry.dart';

void main() {
  group('BoardGeometry', () {
    test('converts between row/column and flat indexes', () {
      expect(BoardGeometry.indexOf(0, 0), 0);
      expect(BoardGeometry.indexOf(8, 8), 80);
      expect(BoardGeometry.indexOf(4, 7), 43);
      expect(BoardGeometry.rowOf(43), 4);
      expect(BoardGeometry.columnOf(43), 7);
      expect(BoardGeometry.boxOf(0), 0);
      expect(BoardGeometry.boxOf(8), 2);
      expect(BoardGeometry.boxOf(80), 8);
      expect(BoardGeometry.boxOf(40), 4);
    });

    test('rejects out-of-range indexes and coordinates', () {
      expect(() => BoardGeometry.indexOf(-1, 0), throwsRangeError);
      expect(() => BoardGeometry.indexOf(0, 9), throwsRangeError);
      expect(() => BoardGeometry.rowOf(-1), throwsRangeError);
      expect(() => BoardGeometry.columnOf(81), throwsRangeError);
      expect(() => BoardGeometry.boxOf(81), throwsRangeError);
    });

    test('builds all rows, columns, and boxes', () {
      expect(BoardGeometry.rows, hasLength(9));
      expect(BoardGeometry.columns, hasLength(9));
      expect(BoardGeometry.boxes, hasLength(9));
      expect(BoardGeometry.rows[0], List<int>.generate(9, (index) => index));
      expect(
        BoardGeometry.rows[8],
        List<int>.generate(9, (index) => 72 + index),
      );
      expect(
        BoardGeometry.columns[0],
        List<int>.generate(9, (index) => index * 9),
      );
      expect(
        BoardGeometry.columns[8],
        List<int>.generate(9, (index) => index * 9 + 8),
      );
      expect(BoardGeometry.boxes[0], [0, 1, 2, 9, 10, 11, 18, 19, 20]);
      expect(BoardGeometry.boxes[8], [60, 61, 62, 69, 70, 71, 78, 79, 80]);
    });

    test('builds 27 units of nine cells each', () {
      expect(BoardGeometry.units, hasLength(27));
      expect(
        BoardGeometry.units.every((unit) => unit.cells.length == 9),
        isTrue,
      );
      expect(
        BoardGeometry.units.where((unit) => unit.type == UnitType.row),
        hasLength(9),
      );
      expect(
        BoardGeometry.units.where((unit) => unit.type == UnitType.column),
        hasLength(9),
      );
      expect(
        BoardGeometry.units.where((unit) => unit.type == UnitType.box),
        hasLength(9),
      );
    });

    test('builds 20 unique, symmetric peers for every cell', () {
      expect(BoardGeometry.peers, hasLength(81));
      for (var index = 0; index < BoardGeometry.cellCount; index++) {
        final peers = BoardGeometry.peers[index];
        expect(peers, hasLength(20));
        expect(peers.toSet(), hasLength(20));
        expect(peers.contains(index), isFalse);
        for (final peer in peers) {
          expect(
            BoardGeometry.peers[peer].contains(index),
            isTrue,
            reason: 'Peer relationship must be symmetric for $index and $peer',
          );
        }
      }
    });

    test('returns the expected peers for the first cell', () {
      expect(BoardGeometry.peers[0], [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        18,
        19,
        20,
        27,
        36,
        45,
        54,
        63,
        72,
      ]);
    });

    test('exposes unmodifiable geometry collections', () {
      expect(() => BoardGeometry.rows[0][0] = 9, throwsUnsupportedError);
      expect(() => BoardGeometry.units[0].cells[0] = 9, throwsUnsupportedError);
      expect(() => BoardGeometry.peers[0][0] = 9, throwsUnsupportedError);
    });
  });
}
