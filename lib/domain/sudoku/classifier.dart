import 'board.dart';
import 'difficulty.dart';
import 'logical_solver.dart';
import 'search_budget.dart';
import 'solver.dart';
import 'techniques.dart';
import 'validator.dart';

enum ClassificationFailureReason {
  invalidBoard,
  contradiction,
  noSolution,
  multipleSolutions,
}

sealed class ClassificationResult {
  const ClassificationResult({required this.clueCount});

  final int clueCount;
}

final class ClassifiedPuzzle extends ClassificationResult {
  ClassifiedPuzzle({
    required this.level,
    required this.logicalResult,
    required super.clueCount,
  });

  final DifficultyLevel level;
  final LogicalSolveResult logicalResult;

  bool get solvedLogically => logicalResult.solved;
}

final class ClassificationFailure extends ClassificationResult {
  const ClassificationFailure({
    required this.reason,
    required super.clueCount,
    this.logicalResult,
  });

  final ClassificationFailureReason reason;
  final LogicalSolveResult? logicalResult;
}

/// The caller's budget expired before classification could finish.
///
/// This is not a property of the puzzle. Callers must discard the attempt and
/// must never treat it as a failure reason or as an Expert classification.
final class ClassificationAborted extends ClassificationResult {
  const ClassificationAborted({required super.clueCount});
}

abstract interface class PuzzleClassifier {
  int get version;

  ClassificationResult classify(SudokuBoard board, {SearchBudget? budget});
}

class DifficultyClassifier implements PuzzleClassifier {
  const DifficultyClassifier({
    this.logicalSolver = const LogicalSolver(),
    this.solutionSolver = const SudokuSolver(),
  });

  static const int currentVersion = 1;

  final LogicalSolver logicalSolver;
  final SudokuSolver solutionSolver;

  @override
  int get version => currentVersion;

  @override
  ClassificationResult classify(SudokuBoard board, {SearchBudget? budget}) {
    final clueCount = board.givenCount;
    final validation = const SudokuValidator().validate(board);
    if (!validation.isValid) {
      return ClassificationFailure(
        reason: ClassificationFailureReason.invalidBoard,
        clueCount: clueCount,
      );
    }

    final logicalOutcome = logicalSolver.solveBounded(board, budget: budget);
    if (logicalOutcome is LogicalSolveAborted) {
      return ClassificationAborted(clueCount: clueCount);
    }
    final logicalResult = (logicalOutcome as LogicalSolveCompleted).result;

    if (logicalResult.hasContradiction) {
      return ClassificationFailure(
        reason: ClassificationFailureReason.contradiction,
        clueCount: clueCount,
        logicalResult: logicalResult,
      );
    }

    if (logicalResult.solved) {
      return ClassifiedPuzzle(
        level: _levelFor(logicalResult),
        logicalResult: logicalResult,
        clueCount: clueCount,
      );
    }

    final solutionOutcome = solutionSolver.countSolutionsBounded(
      board,
      limit: 2,
      budget: budget,
    );
    if (solutionOutcome is SolutionSearchAborted) {
      return ClassificationAborted(clueCount: clueCount);
    }
    final solutionCount = (solutionOutcome as SolutionCount).count;

    if (solutionCount == 0) {
      return ClassificationFailure(
        reason: ClassificationFailureReason.noSolution,
        clueCount: clueCount,
        logicalResult: logicalResult,
      );
    }
    if (solutionCount > 1) {
      return ClassificationFailure(
        reason: ClassificationFailureReason.multipleSolutions,
        clueCount: clueCount,
        logicalResult: logicalResult,
      );
    }

    return ClassifiedPuzzle(
      level: DifficultyLevel.expert,
      logicalResult: logicalResult,
      clueCount: clueCount,
    );
  }

  DifficultyLevel _levelFor(LogicalSolveResult result) {
    final usedTechniques = result.usedTechniques;
    if (usedTechniques.any(
      (technique) => technique.tier == TechniqueTier.tier3,
    )) {
      return DifficultyLevel.hard;
    }
    if (usedTechniques.any(
      (technique) => technique.tier == TechniqueTier.tier2,
    )) {
      return DifficultyLevel.medium;
    }
    return DifficultyLevel.easy;
  }
}
