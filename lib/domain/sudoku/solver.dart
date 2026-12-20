import 'board.dart';
import 'board_geometry.dart';
import 'digit_mask.dart';
import 'search_budget.dart';
import 'validator.dart';

enum SolutionStatus { noSolution, uniqueSolution, multipleSolutions }

sealed class SolverResult {
  const SolverResult();

  SolutionStatus get status;

  SudokuBoard? get solution;
}

final class NoSolutionResult extends SolverResult {
  const NoSolutionResult();

  @override
  SolutionStatus get status => SolutionStatus.noSolution;

  @override
  SudokuBoard? get solution => null;
}

final class UniqueSolutionResult extends SolverResult {
  const UniqueSolutionResult(this.solution);

  @override
  final SudokuBoard solution;

  @override
  SolutionStatus get status => SolutionStatus.uniqueSolution;
}

final class MultipleSolutionsResult extends SolverResult {
  const MultipleSolutionsResult();

  @override
  SolutionStatus get status => SolutionStatus.multipleSolutions;

  @override
  SudokuBoard? get solution => null;
}

/// Outcome of a solve that accepts a [SearchBudget].
sealed class SolverOutcome {
  const SolverOutcome();
}

final class SolverCompleted extends SolverOutcome {
  const SolverCompleted(this.result);

  final SolverResult result;
}

/// The caller's budget expired before the search could finish.
///
/// This is not a solution status. Callers must discard the attempt instead of
/// treating it as "no solution" or "multiple solutions".
final class SolverAborted extends SolverOutcome {
  const SolverAborted();
}

/// Outcome of a solution count that accepts a [SearchBudget].
sealed class SolutionCountResult {
  const SolutionCountResult();
}

final class SolutionCount extends SolutionCountResult {
  const SolutionCount(this.count);

  final int count;
}

final class SolutionSearchAborted extends SolutionCountResult {
  const SolutionSearchAborted();
}

/// The cell selected by the solver's minimum-remaining-values rule.
///
/// This diagnostic type is exposed so tests can pin the MRV order without
/// duplicating the solver's search.
final class MrvChoice {
  const MrvChoice({
    required this.cellIndex,
    required this.row,
    required this.column,
    required this.box,
    required this.candidateMask,
  });

  final int cellIndex;
  final int row;
  final int column;
  final int box;
  final int candidateMask;

  int get candidateCount => DigitMask.count(candidateMask);
}

class SudokuSolver {
  const SudokuSolver();

  static const int budgetCheckInterval = 256;

  SolverResult solve(SudokuBoard board) {
    final outcome = solveBounded(board);
    return switch (outcome) {
      SolverCompleted(:final result) => result,
      SolverAborted() => throw StateError(
        'An unbounded solve cannot be aborted.',
      ),
    };
  }

  SolverOutcome solveBounded(SudokuBoard board, {SearchBudget? budget}) {
    final validation = const SudokuValidator().validate(board);
    if (!validation.isValid) {
      return const SolverCompleted(NoSolutionResult());
    }

    final outcome = _search(board, limit: 2, budget: budget);
    if (outcome.aborted) {
      return const SolverAborted();
    }
    if (outcome.count == 0) {
      return const SolverCompleted(NoSolutionResult());
    }
    if (outcome.count == 1) {
      return SolverCompleted(
        UniqueSolutionResult(
          SudokuBoard.fromValues(outcome.firstSolution!, givens: board.givens),
        ),
      );
    }
    return const SolverCompleted(MultipleSolutionsResult());
  }

  int countSolutions(SudokuBoard board, {int limit = 2}) {
    final outcome = countSolutionsBounded(board, limit: limit);
    return switch (outcome) {
      SolutionCount(:final count) => count,
      SolutionSearchAborted() => throw StateError(
        'An unbounded count cannot be aborted.',
      ),
    };
  }

  SolutionCountResult countSolutionsBounded(
    SudokuBoard board, {
    int limit = 2,
    SearchBudget? budget,
  }) {
    if (limit < 1) {
      throw ArgumentError.value(limit, 'limit', 'The limit must be positive.');
    }
    if (!const SudokuValidator().validate(board).isValid) {
      return const SolutionCount(0);
    }
    final outcome = _search(board, limit: limit, budget: budget);
    if (outcome.aborted) {
      return const SolutionSearchAborted();
    }
    return SolutionCount(outcome.count);
  }

  _SearchOutcome _search(
    SudokuBoard board, {
    required int limit,
    SearchBudget? budget,
  }) {
    final values = List<int>.of(board.values);
    final unitMasks = _buildUnitMasks(values);
    final outcome = _SearchOutcome(limit: limit, budget: budget);
    if (budget?.isExhausted ?? false) {
      outcome.aborted = true;
      return outcome;
    }
    _searchCells(
      values,
      unitMasks.rows,
      unitMasks.columns,
      unitMasks.boxes,
      outcome,
    );
    outcome.flushBudget();
    return outcome;
  }

  /// Returns the cell the search would branch on next, or null when the board
  /// is complete.
  ///
  /// The rule is minimum candidate count, with the lowest cell index winning
  /// ties. A cell with zero candidates is returned as a contradiction marker.
  MrvChoice? selectNextCell(SudokuBoard board) {
    final values = List<int>.of(board.values);
    final unitMasks = _buildUnitMasks(values);
    final choice = _chooseCell(
      values,
      unitMasks.rows,
      unitMasks.columns,
      unitMasks.boxes,
    );
    if (choice == null) {
      return null;
    }
    return MrvChoice(
      cellIndex: choice.index,
      row: choice.row,
      column: choice.column,
      box: choice.box,
      candidateMask: choice.mask,
    );
  }

  _UnitMasks _buildUnitMasks(List<int> values) {
    final rowMasks = List<int>.filled(BoardGeometry.size, 0);
    final columnMasks = List<int>.filled(BoardGeometry.size, 0);
    final boxMasks = List<int>.filled(BoardGeometry.size, 0);

    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      final value = values[index];
      if (value == 0) {
        continue;
      }
      final bit = DigitMask.forDigit(value);
      rowMasks[BoardGeometry.rowOf(index)] |= bit;
      columnMasks[BoardGeometry.columnOf(index)] |= bit;
      boxMasks[BoardGeometry.boxOf(index)] |= bit;
    }

    return _UnitMasks(rowMasks, columnMasks, boxMasks);
  }

  void _searchCells(
    List<int> values,
    List<int> rowMasks,
    List<int> columnMasks,
    List<int> boxMasks,
    _SearchOutcome outcome,
  ) {
    if (outcome.aborted || outcome.count >= outcome.limit) {
      return;
    }

    outcome.nodes++;
    outcome.pendingNodes++;
    if (outcome.pendingNodes >= budgetCheckInterval) {
      outcome.consumePendingBudget();
      if (outcome.budget?.isExhausted ?? false) {
        outcome.aborted = true;
        return;
      }
    }

    final choice = _chooseCell(values, rowMasks, columnMasks, boxMasks);
    if (choice == null) {
      outcome.count++;
      outcome.firstSolution ??= List<int>.of(values);
      return;
    }
    if (choice.mask == DigitMask.none) {
      return;
    }

    for (var digit = 1; digit <= 9; digit++) {
      final bit = DigitMask.forDigit(digit);
      if ((choice.mask & bit) == 0) {
        continue;
      }

      values[choice.index] = digit;
      rowMasks[choice.row] |= bit;
      columnMasks[choice.column] |= bit;
      boxMasks[choice.box] |= bit;

      _searchCells(values, rowMasks, columnMasks, boxMasks, outcome);

      values[choice.index] = 0;
      rowMasks[choice.row] &= ~bit;
      columnMasks[choice.column] &= ~bit;
      boxMasks[choice.box] &= ~bit;

      if (outcome.aborted || outcome.count >= outcome.limit) {
        return;
      }
    }
  }

  _CellChoice? _chooseCell(
    List<int> values,
    List<int> rowMasks,
    List<int> columnMasks,
    List<int> boxMasks,
  ) {
    var bestIndex = -1;
    var bestRow = 0;
    var bestColumn = 0;
    var bestBox = 0;
    var bestMask = 0;
    var bestCount = 10;

    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      if (values[index] != 0) {
        continue;
      }

      final row = BoardGeometry.rowOf(index);
      final column = BoardGeometry.columnOf(index);
      final box = BoardGeometry.boxOf(index);
      final mask =
          DigitMask.all &
          ~(rowMasks[row] | columnMasks[column] | boxMasks[box]);
      final count = DigitMask.count(mask);

      if (count == 0) {
        return _CellChoice(
          index: index,
          row: row,
          column: column,
          box: box,
          mask: DigitMask.none,
        );
      }

      if (count < bestCount) {
        bestIndex = index;
        bestRow = row;
        bestColumn = column;
        bestBox = box;
        bestMask = mask;
        bestCount = count;
      }
    }

    if (bestIndex == -1) {
      return null;
    }

    return _CellChoice(
      index: bestIndex,
      row: bestRow,
      column: bestColumn,
      box: bestBox,
      mask: bestMask,
    );
  }
}

final class _UnitMasks {
  const _UnitMasks(this.rows, this.columns, this.boxes);

  final List<int> rows;
  final List<int> columns;
  final List<int> boxes;
}

final class _CellChoice {
  const _CellChoice({
    required this.index,
    required this.row,
    required this.column,
    required this.box,
    required this.mask,
  });

  final int index;
  final int row;
  final int column;
  final int box;
  final int mask;
}

final class _SearchOutcome {
  _SearchOutcome({required this.limit, this.budget});

  final int limit;
  final SearchBudget? budget;
  int count = 0;
  int nodes = 0;
  int pendingNodes = 0;
  bool aborted = false;
  List<int>? firstSolution;

  void consumePendingBudget() {
    if (pendingNodes == 0) {
      return;
    }
    budget?.consumeNodes(pendingNodes);
    pendingNodes = 0;
  }

  void flushBudget() {
    consumePendingBudget();
  }
}
