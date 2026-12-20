import 'board.dart';
import 'board_geometry.dart';

abstract final class BoardCodec {
  static const String emptyCharacter = '.';

  static List<int> decode(String source) {
    if (source.length != BoardGeometry.cellCount) {
      throw FormatException(
        'Expected ${BoardGeometry.cellCount} cells, got ${source.length}.',
      );
    }

    final values = <int>[];
    for (var index = 0; index < source.length; index++) {
      final character = source[index];
      if (character == emptyCharacter || character == '0') {
        values.add(0);
        continue;
      }

      final codeUnit = character.codeUnitAt(0);
      if (codeUnit < 0x31 || codeUnit > 0x39) {
        throw FormatException(
          'Invalid cell character "$character" at index $index.',
        );
      }
      values.add(codeUnit - 0x30);
    }
    return List<int>.unmodifiable(values);
  }

  static SudokuBoard decodePuzzle(String source) {
    return SudokuBoard.fromPuzzle(decode(source));
  }

  static String encode(Iterable<int> values) {
    final valueList = List<int>.of(values);
    if (valueList.length != BoardGeometry.cellCount) {
      throw ArgumentError.value(
        valueList.length,
        'values',
        'A board must contain exactly ${BoardGeometry.cellCount} cells.',
      );
    }

    final buffer = StringBuffer();
    for (var index = 0; index < valueList.length; index++) {
      final value = valueList[index];
      if (value < 0 || value > 9) {
        throw ArgumentError.value(
          value,
          'values[$index]',
          'A cell value must be between 0 and 9.',
        );
      }
      buffer.write(value == 0 ? emptyCharacter : value.toString());
    }
    return buffer.toString();
  }

  static String encodeBoard(SudokuBoard board) {
    return encode(board.values);
  }
}
