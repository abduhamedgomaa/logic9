import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/classifier.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/logical_solver.dart';
import 'package:logic9/domain/sudoku/search_budget.dart';
import 'package:logic9/domain/sudoku/solver.dart';
import 'package:logic9/domain/sudoku/techniques.dart';

import '../../fixtures/sudoku_puzzles.dart';

final class _StalledLogicalSolver extends LogicalSolver {
  const _StalledLogicalSolver({this.contradiction = false});

  final bool contradiction;

  @override
  LogicalSolveResult solve(SudokuBoard board) {
    return LogicalSolveResult(
      board: board,
      solved: false,
      hasContradiction: contradiction,
      steps: const [],
    );
  }

  @override
  LogicalSolveOutcome solveBounded(SudokuBoard board, {SearchBudget? budget}) {
    return LogicalSolveCompleted(solve(board));
  }
}

final class _SolvedWithStepsSolver extends LogicalSolver {
  const _SolvedWithStepsSolver(this.steps);

  final List<LogicalStep> steps;

  @override
  LogicalSolveResult solve(SudokuBoard board) {
    return LogicalSolveResult(
      board: board,
      solved: true,
      hasContradiction: false,
      steps: steps,
    );
  }

  @override
  LogicalSolveOutcome solveBounded(SudokuBoard board, {SearchBudget? budget}) {
    return LogicalSolveCompleted(solve(board));
  }
}

final class _FixedSolutionCountSolver extends SudokuSolver {
  const _FixedSolutionCountSolver(this.count);

  final int count;

  @override
  int countSolutions(SudokuBoard board, {int limit = 2}) => count;

  @override
  SolutionCountResult countSolutionsBounded(
    SudokuBoard board, {
    int limit = 2,
    SearchBudget? budget,
  }) {
    return SolutionCount(count);
  }
}

void main() {
  const classifier = DifficultyClassifier();

  group('DifficultyClassifier levels', () {
    test('classifies the 45-clue Easy fixture', () {
      final result = classifier.classify(easyPuzzleBoard());

      expect(result, isA<ClassifiedPuzzle>());
      final classified = result as ClassifiedPuzzle;
      expect(classified.level, DifficultyLevel.easy);
      expect(classified.clueCount, 45);
      expect(classified.solvedLogically, isTrue);
      expect(classified.logicalResult.usedTiers, {TechniqueTier.tier1});
    });

    test('classifies the 30-clue Medium fixture', () {
      final result =
          classifier.classify(mediumPuzzleBoard()) as ClassifiedPuzzle;

      expect(result.level, DifficultyLevel.medium);
      expect(result.clueCount, 30);
      expect(result.solvedLogically, isTrue);
      expect(result.logicalResult.usedTiers, contains(TechniqueTier.tier2));
      expect(
        result.logicalResult.usedTiers,
        isNot(contains(TechniqueTier.tier3)),
      );
    });

    test('classifies the 29-clue X-Wing fixture as Hard', () {
      final result = classifier.classify(hardXWingBoard()) as ClassifiedPuzzle;

      expect(result.level, DifficultyLevel.hard);
      expect(result.clueCount, 29);
      expect(result.solvedLogically, isTrue);
      expect(result.logicalResult.usedTiers, contains(TechniqueTier.tier3));
      expect(
        result.logicalResult.usedTechniques,
        contains(SolvingTechnique.xWing),
      );
    });

    test('classifies a logically stalled 25-clue fixture as Expert', () {
      final result =
          classifier.classify(expertPuzzleBoard()) as ClassifiedPuzzle;

      expect(result.level, DifficultyLevel.expert);
      expect(result.clueCount, 25);
      expect(result.solvedLogically, isFalse);
      expect(result.logicalResult.hasContradiction, isFalse);
      expect(result.logicalResult.remainingEmptyCells, greaterThan(0));
    });

    test('classifies an Expert fixture that used Tier 3 but stalled', () {
      final result =
          classifier.classify(expertTier3PuzzleBoard()) as ClassifiedPuzzle;

      expect(result.level, DifficultyLevel.expert);
      expect(result.clueCount, 25);
      expect(result.solvedLogically, isFalse);
      expect(result.logicalResult.usedTiers, contains(TechniqueTier.tier3));
    });

    test('classifies by technique, not by clue count', () {
      final result =
          classifier.classify(classicPuzzleBoard()) as ClassifiedPuzzle;

      expect(result.clueCount, 30);
      expect(result.level, DifficultyLevel.easy);
      expect(result.solvedLogically, isTrue);
    });

    test('classifies an already solved board as Easy with no steps', () {
      final result =
          classifier.classify(classicSolutionBoard()) as ClassifiedPuzzle;

      expect(result.level, DifficultyLevel.easy);
      expect(result.clueCount, 81);
      expect(result.solvedLogically, isTrue);
      expect(result.logicalResult.steps, isEmpty);
    });
  });

  group('DifficultyClassifier failure reasons', () {
    test('rejects an invalid board before solving', () {
      final values = List<int>.of(classicSolutionBoard().values);
      values[1] = values[0];

      final result = classifier.classify(SudokuBoard.fromValues(values));

      expect(result, isA<ClassificationFailure>());
      final failure = result as ClassificationFailure;
      expect(failure.reason, ClassificationFailureReason.invalidBoard);
      expect(failure.logicalResult, isNull);
    });

    test('reports a logical contradiction', () {
      const contradictionClassifier = DifficultyClassifier(
        logicalSolver: _StalledLogicalSolver(contradiction: true),
      );

      final result = contradictionClassifier.classify(mediumPuzzleBoard());

      expect(result, isA<ClassificationFailure>());
      final failure = result as ClassificationFailure;
      expect(failure.reason, ClassificationFailureReason.contradiction);
      expect(failure.logicalResult, isNotNull);
      expect(failure.logicalResult!.hasContradiction, isTrue);
    });

    test('reports no solution after a logical stall', () {
      const noSolutionClassifier = DifficultyClassifier(
        logicalSolver: _StalledLogicalSolver(),
        solutionSolver: _FixedSolutionCountSolver(0),
      );

      final result = noSolutionClassifier.classify(mediumPuzzleBoard());

      expect(result, isA<ClassificationFailure>());
      final failure = result as ClassificationFailure;
      expect(failure.reason, ClassificationFailureReason.noSolution);
      expect(failure.logicalResult, isNotNull);
    });

    test('reports multiple solutions after a logical stall', () {
      const multipleClassifier = DifficultyClassifier(
        logicalSolver: _StalledLogicalSolver(),
        solutionSolver: _FixedSolutionCountSolver(2),
      );

      final result = multipleClassifier.classify(mediumPuzzleBoard());

      expect(result, isA<ClassificationFailure>());
      final failure = result as ClassificationFailure;
      expect(failure.reason, ClassificationFailureReason.multipleSolutions);
      expect(failure.logicalResult, isNotNull);
    });

    test('only accepts a single solution for an Expert classification', () {
      const singleClassifier = DifficultyClassifier(
        logicalSolver: _StalledLogicalSolver(),
        solutionSolver: _FixedSolutionCountSolver(1),
      );

      final result = singleClassifier.classify(mediumPuzzleBoard());

      expect(result, isA<ClassifiedPuzzle>());
      expect((result as ClassifiedPuzzle).level, DifficultyLevel.expert);
    });
  });

  group('DifficultyClassifier tier precedence', () {
    test('Tier 2 application outranks Tier 1 only', () {
      final tierTwoClassifier = DifficultyClassifier(
        logicalSolver: _SolvedWithStepsSolver([
          const PlacementStep(
            technique: SolvingTechnique.nakedSingle,
            cellIndex: 0,
            digit: 1,
          ),
          EliminationStep(
            technique: SolvingTechnique.pointing,
            eliminations: [const CandidateElimination(1, 2)],
          ),
        ]),
      );

      final result =
          tierTwoClassifier.classify(mediumPuzzleBoard()) as ClassifiedPuzzle;

      expect(result.level, DifficultyLevel.medium);
    });

    test('Tier 3 application outranks Tier 2', () {
      final tierThreeClassifier = DifficultyClassifier(
        logicalSolver: _SolvedWithStepsSolver([
          const PlacementStep(
            technique: SolvingTechnique.nakedSingle,
            cellIndex: 0,
            digit: 1,
          ),
          EliminationStep(
            technique: SolvingTechnique.nakedPair,
            eliminations: [const CandidateElimination(1, 2)],
          ),
          EliminationStep(
            technique: SolvingTechnique.xWing,
            eliminations: [const CandidateElimination(2, 3)],
          ),
        ]),
      );

      final result =
          tierThreeClassifier.classify(mediumPuzzleBoard()) as ClassifiedPuzzle;

      expect(result.level, DifficultyLevel.hard);
    });
  });

  group('DifficultyClassifier contract', () {
    test('exposes version 1', () {
      expect(classifier.version, 1);
      expect(DifficultyClassifier.currentVersion, 1);
    });

    test('is deterministic across repeated classifications', () {
      final first = classifier.classify(hardXWingBoard()) as ClassifiedPuzzle;
      final second = classifier.classify(hardXWingBoard()) as ClassifiedPuzzle;

      expect(second.level, first.level);
      expect(second.clueCount, first.clueCount);
      expect(
        second.logicalResult.steps.map((step) => step.technique).toList(),
        first.logicalResult.steps.map((step) => step.technique).toList(),
      );
    });

    test('is safe to reuse after failures', () {
      final failure = classifier.classify(noSolutionBoard());
      final success = classifier.classify(hardXWingBoard());

      expect(failure, isA<ClassificationFailure>());
      expect(success, isA<ClassifiedPuzzle>());
      expect((success as ClassifiedPuzzle).level, DifficultyLevel.hard);
    });
  });
}
