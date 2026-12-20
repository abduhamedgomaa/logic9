import '../../domain/sudoku/board.dart';
import '../../domain/sudoku/board_geometry.dart';
import '../../domain/sudoku/difficulty.dart';
import '../../domain/sudoku/digit_mask.dart';
import '../generation/puzzle_generation_service.dart';

/// Lifecycle of the playable game.
///
/// [generating] is a transient state that keeps the previous [GameSession]
/// intact. Generation failures are reported through
/// [GameState.lastGenerationError], never through a separate status value.
enum GameStatus { idle, generating, ready, paused, completed }

/// A generation failure kept next to the game state.
final class GameGenerationError {
  const GameGenerationError({
    required this.reason,
    required this.difficulty,
    required this.seed,
    this.message,
  });

  final PuzzleGenerationFailureReason reason;
  final DifficultyLevel difficulty;
  final int seed;
  final String? message;

  @override
  String toString() {
    return 'GameGenerationError(${reason.name}, ${difficulty.name}, seed: $seed)';
  }
}

/// Immutable data of one Sudoku session.
///
/// The session deliberately does not contain the game status. Status belongs to
/// [GameState], so the session can be preserved untouched while a new puzzle is
/// being generated. Undo/redo history is also kept outside the session because
/// it is not part of the persisted storage contract.
final class GameSession {
  GameSession({
    required this.id,
    required this.board,
    required this.solution,
    required this.difficulty,
    required this.seed,
    required this.generatorVersion,
    required this.classifierVersion,
    Iterable<int>? notes,
    Iterable<int>? hintedCells,
    this.elapsed = Duration.zero,
    this.mistakes = 0,
    this.hintsUsed = 0,
  }) : notes = List<int>.unmodifiable(_normalizeNotes(notes)),
       hintedCells = Set<int>.unmodifiable(_normalizeHintedCells(hintedCells)) {
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'A session id must not be empty.');
    }
    if (!solution.isComplete) {
      throw ArgumentError.value(
        solution,
        'solution',
        'The solution board must be complete.',
      );
    }
    if (elapsed.isNegative) {
      throw ArgumentError.value(
        elapsed,
        'elapsed',
        'Elapsed time must not be negative.',
      );
    }
    if (mistakes < 0) {
      throw ArgumentError.value(
        mistakes,
        'mistakes',
        'The mistake count must not be negative.',
      );
    }
    if (hintsUsed < 0) {
      throw ArgumentError.value(
        hintsUsed,
        'hintsUsed',
        'The hint count must not be negative.',
      );
    }
  }

  final String id;
  final SudokuBoard board;
  final SudokuBoard solution;
  final DifficultyLevel difficulty;
  final int seed;
  final int generatorVersion;
  final int classifierVersion;

  /// One bitmask per cell. Filled cells and cells without notes use
  /// [DigitMask.none].
  final List<int> notes;

  /// Cells whose current value was revealed by a hint.
  ///
  /// Clearing the cell or changing its value manually removes the marker. Undo
  /// and redo restore the marker together with the board snapshot they apply.
  final Set<int> hintedCells;

  final Duration elapsed;
  final int mistakes;
  final int hintsUsed;

  int noteMaskAt(int index) {
    _checkIndex(index);
    return notes[index];
  }

  bool hasNote(int index, int digit) {
    _checkIndex(index);
    DigitMask.forDigit(digit);
    return DigitMask.contains(notes[index], digit);
  }

  SudokuBoard get puzzle {
    final values = List<int>.generate(
      BoardGeometry.cellCount,
      (index) => board.givenValueAt(index),
    );
    return SudokuBoard.fromValues(values, givens: board.givens);
  }

  GameSession copyWith({
    String? id,
    SudokuBoard? board,
    SudokuBoard? solution,
    DifficultyLevel? difficulty,
    int? seed,
    int? generatorVersion,
    int? classifierVersion,
    Iterable<int>? notes,
    Iterable<int>? hintedCells,
    Duration? elapsed,
    int? mistakes,
    int? hintsUsed,
  }) {
    return GameSession(
      id: id ?? this.id,
      board: board ?? this.board,
      solution: solution ?? this.solution,
      difficulty: difficulty ?? this.difficulty,
      seed: seed ?? this.seed,
      generatorVersion: generatorVersion ?? this.generatorVersion,
      classifierVersion: classifierVersion ?? this.classifierVersion,
      notes: notes ?? this.notes,
      hintedCells: hintedCells ?? this.hintedCells,
      elapsed: elapsed ?? this.elapsed,
      mistakes: mistakes ?? this.mistakes,
      hintsUsed: hintsUsed ?? this.hintsUsed,
    );
  }

  @override
  String toString() {
    return 'GameSession(${difficulty.name}, seed: $seed, '
        'empty: ${board.emptyCellCount})';
  }

  static List<int> _normalizeNotes(Iterable<int>? notes) {
    if (notes == null) {
      return List<int>.filled(BoardGeometry.cellCount, DigitMask.none);
    }
    final list = List<int>.of(notes);
    if (list.length != BoardGeometry.cellCount) {
      throw ArgumentError.value(
        list.length,
        'notes',
        'Notes must contain exactly ${BoardGeometry.cellCount} cells.',
      );
    }
    for (var index = 0; index < list.length; index++) {
      final mask = list[index];
      if (mask < 0 || (mask & ~DigitMask.all) != 0) {
        throw ArgumentError.value(
          mask,
          'notes[$index]',
          'A note mask must only use digits 1 through 9.',
        );
      }
    }
    return list;
  }

  static Set<int> _normalizeHintedCells(Iterable<int>? hintedCells) {
    if (hintedCells == null) {
      return <int>{};
    }
    final cells = Set<int>.of(hintedCells);
    for (final index in cells) {
      _checkIndex(index);
    }
    return cells;
  }

  static void _checkIndex(int index) {
    RangeError.checkValueInInterval(
      index,
      0,
      BoardGeometry.cellCount - 1,
      'index',
    );
  }
}

/// Immutable state exposed by the game controller.
final class GameState {
  const GameState({
    required this.status,
    required this.session,
    required this.lastGenerationError,
    required this.canUndo,
    required this.canRedo,
  });

  factory GameState.idle() {
    return const GameState(
      status: GameStatus.idle,
      session: null,
      lastGenerationError: null,
      canUndo: false,
      canRedo: false,
    );
  }

  final GameStatus status;

  /// The current session.
  ///
  /// While [status] is [GameStatus.generating], this still holds the previous
  /// session unchanged, or null when no game existed before.
  final GameSession? session;

  final GameGenerationError? lastGenerationError;
  final bool canUndo;
  final bool canRedo;

  bool get isGenerating => status == GameStatus.generating;

  bool get hasSession => session != null;

  @override
  String toString() {
    return 'GameState(${status.name}, session: $session, '
        'undo: $canUndo, redo: $canRedo)';
  }
}
