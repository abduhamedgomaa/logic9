import 'board.dart';
import 'board_geometry.dart';
import 'candidates.dart';
import 'digit_mask.dart';
import 'search_budget.dart';
import 'techniques.dart';

final class LogicalSolveResult {
  LogicalSolveResult({
    required this.board,
    required this.solved,
    required this.hasContradiction,
    required Iterable<LogicalStep> steps,
  }) : steps = List<LogicalStep>.unmodifiable(steps);

  final SudokuBoard board;
  final bool solved;
  final bool hasContradiction;
  final List<LogicalStep> steps;

  int get remainingEmptyCells => board.emptyCellCount;

  Set<SolvingTechnique> get usedTechniques {
    return Set<SolvingTechnique>.unmodifiable(
      steps.map((step) => step.technique),
    );
  }

  Set<TechniqueTier> get usedTiers {
    return Set<TechniqueTier>.unmodifiable(
      usedTechniques.map((technique) => technique.tier),
    );
  }

  Map<SolvingTechnique, int> get applicationCounts {
    final counts = <SolvingTechnique, int>{};
    for (final step in steps) {
      counts.update(step.technique, (count) => count + 1, ifAbsent: () => 1);
    }
    return Map<SolvingTechnique, int>.unmodifiable(counts);
  }
}

/// Outcome of a logical solve that accepts a [SearchBudget].
sealed class LogicalSolveOutcome {
  const LogicalSolveOutcome();
}

final class LogicalSolveCompleted extends LogicalSolveOutcome {
  const LogicalSolveCompleted(this.result);

  final LogicalSolveResult result;
}

final class LogicalSolveAborted extends LogicalSolveOutcome {
  const LogicalSolveAborted();
}

class LogicalSolver {
  const LogicalSolver();

  static const int version = 1;

  LogicalSolveResult solve(SudokuBoard board) {
    final outcome = solveBounded(board);
    return switch (outcome) {
      LogicalSolveCompleted(:final result) => result,
      LogicalSolveAborted() => throw StateError(
        'An unbounded logical solve cannot be aborted.',
      ),
    };
  }

  LogicalSolveOutcome solveBounded(SudokuBoard board, {SearchBudget? budget}) {
    final values = List<int>.of(board.values);
    final masks = List<int>.of(
      const CandidateCalculator().candidateMasks(board),
    );
    final steps = <LogicalStep>[];

    if (_hasContradiction(values, masks)) {
      return LogicalSolveCompleted(
        _result(board, values, steps, hasContradiction: true),
      );
    }

    while (true) {
      if (_isComplete(values)) {
        return LogicalSolveCompleted(_result(board, values, steps));
      }
      if (budget?.isExhausted ?? false) {
        return const LogicalSolveAborted();
      }

      final step = _findNextStep(values, masks);
      if (step == null) {
        return LogicalSolveCompleted(_result(board, values, steps));
      }

      _applyStep(step, values, masks);
      steps.add(step);

      if (_hasContradiction(values, masks)) {
        return LogicalSolveCompleted(
          _result(board, values, steps, hasContradiction: true),
        );
      }
    }
  }

  LogicalStep? _findNextStep(List<int> values, List<int> masks) {
    return LogicalTechniques.findNakedSingle(values, masks) ??
        LogicalTechniques.findHiddenSingle(values, masks) ??
        LogicalTechniques.findPointing(masks) ??
        LogicalTechniques.findClaiming(masks) ??
        LogicalTechniques.findNakedPair(masks) ??
        LogicalTechniques.findHiddenPair(masks) ??
        LogicalTechniques.findNakedTriple(masks) ??
        LogicalTechniques.findHiddenTriple(masks) ??
        LogicalTechniques.findXWing(masks);
  }

  void _applyStep(LogicalStep step, List<int> values, List<int> masks) {
    if (step is PlacementStep) {
      final bit = DigitMask.forDigit(step.digit);
      values[step.cellIndex] = step.digit;
      masks[step.cellIndex] = DigitMask.none;
      for (final peer in BoardGeometry.peers[step.cellIndex]) {
        masks[peer] &= ~bit;
      }
      return;
    }

    if (step is EliminationStep) {
      for (final elimination in step.eliminations) {
        masks[elimination.cellIndex] &= ~DigitMask.forDigit(elimination.digit);
      }
    }
  }

  bool _hasContradiction(List<int> values, List<int> masks) {
    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      if (values[index] == 0 && masks[index] == DigitMask.none) {
        return true;
      }
    }
    return false;
  }

  bool _isComplete(List<int> values) {
    for (final value in values) {
      if (value == 0) {
        return false;
      }
    }
    return true;
  }

  LogicalSolveResult _result(
    SudokuBoard source,
    List<int> values,
    List<LogicalStep> steps, {
    bool hasContradiction = false,
  }) {
    return LogicalSolveResult(
      board: SudokuBoard.fromValues(values, givens: source.givens),
      solved: !hasContradiction && _isComplete(values),
      hasContradiction: hasContradiction,
      steps: steps,
    );
  }
}
