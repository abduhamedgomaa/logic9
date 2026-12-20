import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/board_codec.dart';

import '../../fixtures/sudoku_puzzles.dart';

void main() {
  group('BoardCodec', () {
    test('decodes a known puzzle', () {
      final values = BoardCodec.decode(classicPuzzle);

      expect(values, hasLength(81));
      expect(values[0], 5);
      expect(values[1], 3);
      expect(values[2], 0);
      expect(values[80], 9);
    });

    test('accepts both dot and zero as empty cells', () {
      final dotForm = '.' * 81;
      final zeroForm = '0' * 81;

      expect(BoardCodec.decode(dotForm), everyElement(0));
      expect(BoardCodec.decode(zeroForm), everyElement(0));
    });

    test('encodes values in 81-character form', () {
      final values = List<int>.filled(81, 0);
      values[0] = 5;
      values[80] = 9;

      final encoded = BoardCodec.encode(values);

      expect(encoded, hasLength(81));
      expect(encoded[0], '5');
      expect(encoded[80], '9');
      expect(encoded[1], '.');
    });

    test('round-trips puzzle values', () {
      final values = BoardCodec.decode(classicPuzzle);
      final encoded = BoardCodec.encode(values);
      expect(encoded, classicPuzzle.replaceAll('0', '.'));
      expect(BoardCodec.decode(encoded), values);
    });

    test('decodes and encodes a board', () {
      final board = BoardCodec.decodePuzzle(classicPuzzle);
      expect(board.isGivenAt(0), isTrue);
      expect(board.valueAt(0), 5);
      expect(BoardCodec.encodeBoard(board), classicPuzzle.replaceAll('0', '.'));
    });

    test('rejects invalid lengths', () {
      expect(() => BoardCodec.decode(''), throwsFormatException);
      expect(() => BoardCodec.decode('.' * 80), throwsFormatException);
      expect(() => BoardCodec.decode('.' * 82), throwsFormatException);
      expect(
        () => BoardCodec.encode(List<int>.filled(80, 0)),
        throwsArgumentError,
      );
      expect(
        () => BoardCodec.encode(List<int>.filled(82, 0)),
        throwsArgumentError,
      );
    });

    test('rejects invalid characters', () {
      final invalid = '${'.' * 80}x';
      expect(() => BoardCodec.decode(invalid), throwsFormatException);

      final negative = '${'.' * 80}-';
      expect(() => BoardCodec.decode(negative), throwsFormatException);
    });

    test('rejects invalid values during encoding', () {
      expect(
        () => BoardCodec.encode(List<int>.filled(81, 0)..[0] = 10),
        throwsArgumentError,
      );
      expect(
        () => BoardCodec.encode(List<int>.filled(81, 0)..[0] = -1),
        throwsArgumentError,
      );
    });

    test('returns an unmodifiable decoded list', () {
      final values = BoardCodec.decode(classicPuzzle);
      expect(() => values[0] = 0, throwsUnsupportedError);
    });

    test('creates a puzzle board from a string', () {
      final board = BoardCodec.decodePuzzle(classicPuzzle);
      expect(board, isA<SudokuBoard>());
      expect(board.givenCount, greaterThan(0));
    });
  });
}
