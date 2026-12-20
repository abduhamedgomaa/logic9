import '../../../application/game/game_state.dart';
import '../../../domain/sudoku/board_geometry.dart';
import 'game_formatters.dart';
import 'game_strings.dart';

/// Visual background category for one board cell.
enum CellBackground { none, peer, sameDigit, error, hinted, selected }

/// Presentation-only description of one cell.
///
/// It is derived from the immutable session and never mutates it.
final class CellViewData {
  const CellViewData({
    required this.index,
    required this.value,
    required this.isGiven,
    required this.isSelected,
    required this.isPeer,
    required this.isSameDigit,
    required this.isError,
    required this.isHinted,
    required this.isFlashing,
  });

  factory CellViewData.empty(int index) {
    return CellViewData(
      index: index,
      value: 0,
      isGiven: false,
      isSelected: false,
      isPeer: false,
      isSameDigit: false,
      isError: false,
      isHinted: false,
      isFlashing: false,
    );
  }

  final int index;
  final int value;
  final bool isGiven;
  final bool isSelected;
  final bool isPeer;
  final bool isSameDigit;
  final bool isError;
  final bool isHinted;
  final bool isFlashing;

  bool get isEmpty => value == 0;

  CellBackground get background {
    if (isSelected) {
      return CellBackground.selected;
    }
    if (isHinted) {
      return CellBackground.hinted;
    }
    if (isError) {
      return CellBackground.error;
    }
    if (isSameDigit) {
      return CellBackground.sameDigit;
    }
    if (isPeer) {
      return CellBackground.peer;
    }
    return CellBackground.none;
  }
}

/// Derived board presentation for the current state.
final class GameViewData {
  GameViewData._({
    required this.state,
    required this.selectedIndex,
    required this.hintedIndex,
    required List<CellViewData> cells,
  }) : cells = List<CellViewData>.unmodifiable(cells);

  factory GameViewData({
    required GameState state,
    int? selectedIndex,
    int? hintedIndex,
    Set<int> flashingCells = const <int>{},
  }) {
    final session = state.session;
    final validSelected = _validIndex(selectedIndex);
    final validHinted = _validIndex(hintedIndex);

    if (session == null) {
      return GameViewData._(
        state: state,
        selectedIndex: null,
        hintedIndex: null,
        cells: List<CellViewData>.generate(
          BoardGeometry.cellCount,
          CellViewData.empty,
        ),
      );
    }

    final board = session.board;
    final solution = session.solution;
    final selectedValue = validSelected == null
        ? 0
        : board.valueAt(validSelected);
    final peers = validSelected == null
        ? const <int>{}
        : BoardGeometry.peers[validSelected].toSet();

    final cells = List<CellViewData>.generate(BoardGeometry.cellCount, (index) {
      final value = board.valueAt(index);
      final isGiven = board.isGivenAt(index);
      return CellViewData(
        index: index,
        value: value,
        isGiven: isGiven,
        isSelected: index == validSelected,
        isPeer: peers.contains(index),
        isSameDigit:
            index != validSelected &&
            selectedValue != 0 &&
            value == selectedValue,
        isError: !isGiven && value != 0 && value != solution.valueAt(index),
        isHinted: index == validHinted,
        isFlashing: flashingCells.contains(index),
      );
    });

    return GameViewData._(
      state: state,
      selectedIndex: validSelected,
      hintedIndex: validHinted,
      cells: cells,
    );
  }

  final GameState state;
  final int? selectedIndex;
  final int? hintedIndex;
  final List<CellViewData> cells;

  GameStatus get status => state.status;

  bool get hasSession => state.session != null;

  bool get canEdit => status == GameStatus.ready && hasSession;

  CellViewData? get selectedCell {
    final index = selectedIndex;
    return index == null ? null : cells[index];
  }

  bool get canEnterValue {
    final cell = selectedCell;
    return canEdit && cell != null && !cell.isGiven;
  }

  bool get canClear {
    final cell = selectedCell;
    return canEdit && cell != null && !cell.isGiven && !cell.isEmpty;
  }

  bool get canUseHint {
    final session = state.session;
    return canEdit && session != null && session.board.emptyCellCount > 0;
  }

  CellViewData cellAt(int index) {
    RangeError.checkValueInInterval(
      index,
      0,
      BoardGeometry.cellCount - 1,
      'index',
    );
    return cells[index];
  }

  static int? _validIndex(int? index) {
    if (index == null || index < 0 || index >= BoardGeometry.cellCount) {
      return null;
    }
    return index;
  }
}

enum GameMessageTone { neutral, accent, success, error }

/// Short status line shown under the controls.
final class GameMessage {
  const GameMessage(this.text, this.tone);

  final String text;
  final GameMessageTone tone;
}

/// Derives the status copy shown to the player.
GameMessage buildGameMessage({required GameViewData view}) {
  switch (view.status) {
    case GameStatus.completed:
      return const GameMessage(
        GameStrings.completedTitle,
        GameMessageTone.success,
      );
    case GameStatus.generating:
      return const GameMessage(GameStrings.generating, GameMessageTone.accent);
    case GameStatus.paused:
      return const GameMessage(
        GameStrings.pausedTitle,
        GameMessageTone.neutral,
      );
    case GameStatus.idle:
    case GameStatus.ready:
      break;
  }

  final error = view.state.lastGenerationError;
  if (error != null) {
    return GameMessage(
      '${generationErrorMessage(error)} ${GameStrings.retryHint}',
      GameMessageTone.error,
    );
  }

  if (!view.hasSession) {
    return const GameMessage(GameStrings.noGame, GameMessageTone.neutral);
  }

  if (view.hintedIndex != null) {
    return const GameMessage(GameStrings.hintApplied, GameMessageTone.accent);
  }

  final cell = view.selectedCell;
  if (cell == null) {
    return const GameMessage(GameStrings.selectCell, GameMessageTone.neutral);
  }
  if (cell.isGiven) {
    return const GameMessage(GameStrings.givenCell, GameMessageTone.neutral);
  }
  if (cell.isError) {
    return const GameMessage(GameStrings.wrongDigit, GameMessageTone.error);
  }
  if (!cell.isEmpty) {
    return const GameMessage(GameStrings.editableCell, GameMessageTone.neutral);
  }
  return const GameMessage(GameStrings.chooseDigit, GameMessageTone.neutral);
}
