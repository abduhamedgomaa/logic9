import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/board_codec.dart';

const String classicPuzzle =
    '530070000'
    '600195000'
    '098000060'
    '800060003'
    '400803001'
    '700020006'
    '060000280'
    '000419005'
    '000080079';

const String classicSolution =
    '534678912'
    '672195348'
    '198342567'
    '859761423'
    '426853791'
    '713924856'
    '961537284'
    '287419635'
    '345286179';

/// A 29-clue puzzle that requires an X-Wing after Tier 1 and Tier 2.
///
/// Its first MRV branch is cell 0 with candidates {3, 4}; placing 3 leads to a
/// contradiction, so the backtracking solver must undo that branch.
const String hardXWingPuzzle =
    '.8.267...'
    '.7.3.5...'
    '....8...7'
    '...6.2.15'
    '.....3.9.'
    '1.....6..'
    '2.......8'
    '53.9.....'
    '.487261.3';

/// The X-Wing puzzle with its forced singles filled in.
///
/// The backtracking solver branches at cell 0 with candidates {3, 4} on its
/// very first move, and the digit 3 leads to a contradiction.
const String backtrackingPuzzle =
    '.8.267...'
    '.7.3.5...'
    '....8...7'
    '.9.6.2.15'
    '.....3.9.'
    '1.....6..'
    '2.......8'
    '53.9.....'
    '948726153';

/// A 45-clue puzzle solved by Tier 1 only.
const String easyPuzzle =
    '..6312589'
    '..19.....'
    '.9.76421.'
    '.64.273..'
    '3.56.9721'
    '.128...4.'
    '1..49.6.2'
    '..9276...'
    '6....1894';

/// A 30-clue puzzle solved with Tier 2 and without Tier 3.
const String mediumPuzzle =
    '.5..4....'
    '.47...9.5'
    '....5....'
    '63.9.5.24'
    '..48.3.9.'
    '9..7...6.'
    '..3.9..7.'
    '.7..8...9'
    '5....23.6';

/// A 25-clue puzzle that stalls before Tier 3.
const String expertPuzzle =
    '....214..'
    '.7..6....'
    '...3...7.'
    '.9.1.....'
    '4..9.8.1.'
    '7.2...93.'
    '.5....7.1'
    '.....5..3'
    '98.....6.';

/// A 25-clue puzzle that applies an X-Wing but still stalls.
const String expertTier3Puzzle =
    '..584.3..'
    '.....1..7'
    '7..6.3..1'
    '6.......4'
    '52..8.93.'
    '........2'
    '.4...6.1.'
    '..9.154..'
    '.........';

SudokuBoard classicPuzzleBoard() {
  return BoardCodec.decodePuzzle(classicPuzzle);
}

SudokuBoard classicSolutionBoard() {
  return BoardCodec.decodePuzzle(classicSolution);
}

SudokuBoard hardXWingBoard() {
  return BoardCodec.decodePuzzle(hardXWingPuzzle);
}

SudokuBoard backtrackingBoard() {
  return BoardCodec.decodePuzzle(backtrackingPuzzle);
}

SudokuBoard easyPuzzleBoard() {
  return BoardCodec.decodePuzzle(easyPuzzle);
}

SudokuBoard mediumPuzzleBoard() {
  return BoardCodec.decodePuzzle(mediumPuzzle);
}

SudokuBoard expertPuzzleBoard() {
  return BoardCodec.decodePuzzle(expertPuzzle);
}

SudokuBoard expertTier3PuzzleBoard() {
  return BoardCodec.decodePuzzle(expertTier3Puzzle);
}

SudokuBoard noSolutionBoard() {
  final values = List<int>.filled(81, 0);
  for (var column = 1; column < 9; column++) {
    values[column] = column;
  }
  values[9] = 9;
  return SudokuBoard.fromPuzzle(values);
}

SudokuBoard multipleSolutionBoard() {
  final values = List<int>.filled(81, 0);
  values[40] = 5;
  return SudokuBoard.fromPuzzle(values);
}
