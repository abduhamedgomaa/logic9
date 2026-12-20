import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/application/game/game_state.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/features/game/presentation/game_strings.dart';
import 'package:logic9/features/game/presentation/game_view_data.dart';

import '../../../fixtures/sudoku_puzzles.dart';

void main() {
  GameSession session({
    SudokuBoard? board,
    SudokuBoard? solution,
    Iterable<int>? notes,
    Iterable<int>? hintedCells,
    int hintsUsed = 0,
    int mistakes = 0,
    Duration elapsed = Duration.zero,
  }) {
    return GameSession(
      id: 'session-1',
      board: board ?? classicPuzzleBoard(),
      solution: solution ?? classicSolutionBoard(),
      difficulty: DifficultyLevel.easy,
      seed: 1,
      generatorVersion: 1,
      classifierVersion: 1,
      notes: notes,
      hintedCells: hintedCells,
      hintsUsed: hintsUsed,
      mistakes: mistakes,
      elapsed: elapsed,
    );
  }

  GameState state({
    GameStatus status = GameStatus.ready,
    GameSession? game,
    GameGenerationError? error,
    bool canUndo = false,
    bool canRedo = false,
  }) {
    return GameState(
      status: status,
      session: game,
      lastGenerationError: error,
      canUndo: canUndo,
      canRedo: canRedo,
    );
  }

  group('GameViewData', () {
    test('builds an empty 81-cell board when there is no session', () {
      final view = GameViewData(state: state(status: GameStatus.idle));

      expect(view.cells, hasLength(81));
      expect(view.hasSession, isFalse);
      expect(view.selectedIndex, isNull);
      expect(view.selectedCell, isNull);
      expect(view.canEdit, isFalse);
      expect(view.canEnterValue, isFalse);
      expect(view.canUseHint, isFalse);
      expect(view.cellAt(0).background, CellBackground.none);
      expect(view.cellAt(80).value, 0);
    });

    test('marks the selected cell, its peers, and matching digits', () {
      final view = GameViewData(
        state: state(game: session()),
        selectedIndex: 0,
      );

      expect(view.selectedIndex, 0);
      expect(view.cellAt(0).isSelected, isTrue);
      expect(view.cellAt(0).background, CellBackground.selected);

      // Same row, same column, and same box.
      expect(view.cellAt(1).isPeer, isTrue);
      expect(view.cellAt(10).isPeer, isTrue);
      expect(view.cellAt(4).isPeer, isTrue);
      expect(view.cellAt(40).isPeer, isFalse);

      // Cell 0 is a given 5; cell 14 is also a 5 outside the peer set.
      expect(view.cellAt(14).isSameDigit, isTrue);
      expect(view.cellAt(14).isPeer, isFalse);
      expect(view.cellAt(14).background, CellBackground.sameDigit);
      expect(view.cellAt(40).isSameDigit, isFalse);
    });

    test('does not tint matching digits when the selected cell is empty', () {
      final view = GameViewData(
        state: state(game: session()),
        selectedIndex: 2,
      );

      expect(view.cellAt(2).isEmpty, isTrue);
      expect(view.cellAt(14).isSameDigit, isFalse);
      expect(view.cellAt(14).isPeer, isFalse);
    });

    test(
      'marks player mistakes only, and keeps selection above error tint',
      () {
        final board = classicPuzzleBoard().withValue(2, 1);
        final game = session(board: board);

        final unselected = GameViewData(state: state(game: game));
        expect(unselected.cellAt(2).isError, isTrue);
        expect(unselected.cellAt(2).background, CellBackground.error);
        expect(unselected.cellAt(0).isError, isFalse);

        final selected = GameViewData(
          state: state(game: game),
          selectedIndex: 2,
        );
        expect(selected.cellAt(2).isError, isTrue);
        expect(selected.cellAt(2).background, CellBackground.selected);
      },
    );

    test('marks a hinted cell with the hint tint', () {
      final view = GameViewData(state: state(game: session()), hintedIndex: 2);

      expect(view.hintedIndex, 2);
      expect(view.cellAt(2).isHinted, isTrue);
      expect(view.cellAt(2).background, CellBackground.hinted);
      expect(view.cellAt(1).isHinted, isFalse);
    });

    test('marks flashing cells without changing gameplay data', () {
      final game = session();
      final view = GameViewData(
        state: state(game: game),
        flashingCells: const <int>{0, 1, 2},
      );

      expect(view.cellAt(0).isFlashing, isTrue);
      expect(view.cellAt(2).isFlashing, isTrue);
      expect(view.cellAt(3).isFlashing, isFalse);
      expect(view.cellAt(0).value, game.board.valueAt(0));
    });

    test('ignores out-of-range selection and hint indices', () {
      final view = GameViewData(
        state: state(game: session()),
        selectedIndex: 99,
        hintedIndex: -1,
      );

      expect(view.selectedIndex, isNull);
      expect(view.hintedIndex, isNull);
      expect(view.selectedCell, isNull);
      expect(() => view.cellAt(81), throwsRangeError);
      expect(() => view.cellAt(-1), throwsRangeError);
    });

    test('derives edit availability from status and selection', () {
      final ready = state(game: session());

      final none = GameViewData(state: ready);
      expect(none.canEnterValue, isFalse);
      expect(none.canClear, isFalse);

      final given = GameViewData(state: ready, selectedIndex: 0);
      expect(given.canEnterValue, isFalse);
      expect(given.canClear, isFalse);
      expect(given.canUseHint, isTrue);

      final empty = GameViewData(state: ready, selectedIndex: 2);
      expect(empty.canEnterValue, isTrue);
      expect(empty.canClear, isFalse);

      final filledBoard = classicPuzzleBoard().withValue(2, 4);
      final filled = GameViewData(
        state: state(game: session(board: filledBoard)),
        selectedIndex: 2,
      );
      expect(filled.canEnterValue, isTrue);
      expect(filled.canClear, isTrue);

      final paused = GameViewData(
        state: state(status: GameStatus.paused, game: session()),
        selectedIndex: 2,
      );
      expect(paused.canEdit, isFalse);
      expect(paused.canEnterValue, isFalse);
      expect(paused.canClear, isFalse);
      expect(paused.canUseHint, isFalse);

      final completed = GameViewData(
        state: state(
          status: GameStatus.completed,
          game: session(board: classicSolutionBoard()),
        ),
        selectedIndex: 2,
      );
      expect(completed.canEdit, isFalse);
      expect(completed.canUseHint, isFalse);
    });
  });

  group('buildGameMessage', () {
    GameMessage messageFor(
      GameStatus status,
      GameSession? game, {
      GameGenerationError? error,
      int? selectedIndex,
      int? hintedIndex,
    }) {
      final view = GameViewData(
        state: state(status: status, game: game, error: error),
        selectedIndex: selectedIndex,
        hintedIndex: hintedIndex,
      );
      return buildGameMessage(view: view);
    }

    test('prioritises completion, generation, and pause', () {
      final completed = messageFor(
        GameStatus.completed,
        session(),
        selectedIndex: 2,
      );
      expect(completed.text, GameStrings.completedTitle);
      expect(completed.tone, GameMessageTone.success);

      final generating = messageFor(GameStatus.generating, null);
      expect(generating.text, GameStrings.generating);
      expect(generating.tone, GameMessageTone.accent);

      final paused = messageFor(
        GameStatus.paused,
        session(),
        error: const GameGenerationError(
          reason: PuzzleGenerationFailureReason.timedOut,
          difficulty: DifficultyLevel.easy,
          seed: 1,
        ),
        selectedIndex: 2,
      );
      expect(paused.text, GameStrings.pausedTitle);
      expect(paused.tone, GameMessageTone.neutral);
    });

    test('shows generation errors with a retry hint', () {
      final message = messageFor(
        GameStatus.ready,
        session(),
        error: const GameGenerationError(
          reason: PuzzleGenerationFailureReason.attemptsExhausted,
          difficulty: DifficultyLevel.hard,
          seed: 3,
        ),
      );

      expect(message.tone, GameMessageTone.error);
      expect(message.text, contains(GameStrings.retryHint));
      expect(message.text, contains('تعذّر توليد لغز'));
    });

    test('explains the idle state', () {
      final message = messageFor(GameStatus.idle, null);
      expect(message.text, GameStrings.noGame);
      expect(message.tone, GameMessageTone.neutral);
    });

    test('shows the temporary hint feedback', () {
      final message = messageFor(
        GameStatus.ready,
        session(),
        selectedIndex: 2,
        hintedIndex: 2,
      );
      expect(message.text, GameStrings.hintApplied);
      expect(message.tone, GameMessageTone.accent);
    });

    test('describes the current selection', () {
      final noSelection = messageFor(GameStatus.ready, session());
      expect(noSelection.text, GameStrings.selectCell);
      expect(noSelection.tone, GameMessageTone.neutral);

      final given = messageFor(GameStatus.ready, session(), selectedIndex: 0);
      expect(given.text, GameStrings.givenCell);
      expect(given.tone, GameMessageTone.neutral);

      final wrong = messageFor(
        GameStatus.ready,
        session(board: classicPuzzleBoard().withValue(2, 1)),
        selectedIndex: 2,
      );
      expect(wrong.text, GameStrings.wrongDigit);
      expect(wrong.tone, GameMessageTone.error);

      final filled = messageFor(
        GameStatus.ready,
        session(board: classicPuzzleBoard().withValue(2, 4)),
        selectedIndex: 2,
      );
      expect(filled.text, GameStrings.editableCell);
      expect(filled.tone, GameMessageTone.neutral);

      final empty = messageFor(GameStatus.ready, session(), selectedIndex: 2);
      expect(empty.text, GameStrings.chooseDigit);
      expect(empty.tone, GameMessageTone.neutral);
    });
  });
}
