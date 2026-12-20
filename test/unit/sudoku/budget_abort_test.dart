import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/classifier.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/generator.dart';
import 'package:logic9/domain/sudoku/logical_solver.dart';
import 'package:logic9/domain/sudoku/search_budget.dart';
import 'package:logic9/domain/sudoku/solver.dart';

import '../../fixtures/sudoku_puzzles.dart';

void main() {
  const exhausted = _ExhaustedBudget();

  group('SudokuSolver budget aborts', () {
    test('countSolutionsBounded returns a typed abort', () {
      final result = const SudokuSolver().countSolutionsBounded(
        classicPuzzleBoard(),
        limit: 2,
        budget: exhausted,
      );

      expect(result, isA<SolutionSearchAborted>());
    });

    test('solveBounded returns a typed abort', () {
      final result = const SudokuSolver().solveBounded(
        classicPuzzleBoard(),
        budget: exhausted,
      );

      expect(result, isA<SolverAborted>());
    });

    test('without a budget the legacy APIs keep their behavior', () {
      const solver = SudokuSolver();

      expect(solver.countSolutions(classicPuzzleBoard()), 1);
      expect(solver.solve(classicPuzzleBoard()), isA<UniqueSolutionResult>());
    });

    test('an aborted count is never reported as zero solutions', () {
      final result = const SudokuSolver().countSolutionsBounded(
        classicPuzzleBoard(),
        budget: exhausted,
      );

      expect(result, isNot(isA<SolutionCount>()));
      expect(result, isA<SolutionSearchAborted>());
    });
  });

  group('LogicalSolver budget aborts', () {
    test('returns a typed abort instead of a stall', () {
      final result = const LogicalSolver().solveBounded(
        easyPuzzleBoard(),
        budget: exhausted,
      );

      expect(result, isA<LogicalSolveAborted>());
    });

    test('without a budget the legacy API keeps its behavior', () {
      final result = const LogicalSolver().solve(easyPuzzleBoard());

      expect(result.solved, isTrue);
      expect(result.hasContradiction, isFalse);
    });
  });

  group('DifficultyClassifier budget aborts', () {
    test('returns ClassificationAborted before classifying', () {
      final result = const DifficultyClassifier().classify(
        easyPuzzleBoard(),
        budget: exhausted,
      );

      expect(result, isA<ClassificationAborted>());
      expect(result, isNot(isA<ClassifiedPuzzle>()));
      expect(result, isNot(isA<ClassificationFailure>()));
    });

    test('aborts during the uniqueness check after a logical stall', () {
      const classifier = DifficultyClassifier(
        logicalSolver: _StalledLogicalSolver(),
        solutionSolver: _AbortingSolutionSolver(),
      );

      final result = classifier.classify(
        expertPuzzleBoard(),
        budget: const UnlimitedSearchBudget(),
      );

      expect(result, isA<ClassificationAborted>());
    });

    test('an aborted logical solve is not treated as Expert', () {
      final result = const DifficultyClassifier().classify(
        expertPuzzleBoard(),
        budget: exhausted,
      );

      expect(result, isA<ClassificationAborted>());
      expect(result, isNot(isA<ClassifiedPuzzle>()));
    });
  });

  group('SudokuGenerator budget aborts', () {
    test('a node cap produces a typed failure, never a puzzle', () {
      final result = SudokuGenerator().generate(
        seed: 1,
        config: GenerationConfig(
          difficulty: DifficultyLevel.easy,
          maxAttempts: 5,
          timeLimit: const Duration(seconds: 30),
          maxSearchNodes: 1,
        ),
      );

      expect(result, isA<GenerationFailure>());
      final failure = result as GenerationFailure;
      expect(failure.reason, GenerationFailureReason.searchBudgetExhausted);
      expect(failure.searchNodes, greaterThan(0));
      expect(failure.requestedDifficulty, DifficultyLevel.easy);
    });

    test('a wall-clock limit still produces timedOut', () {
      final result =
          SudokuGenerator(
            timerFactory: () => const _FixedTimer(Duration(seconds: 10)),
          ).generate(
            seed: 9,
            config: GenerationConfig(
              difficulty: DifficultyLevel.expert,
              timeLimit: const Duration(seconds: 10),
            ),
          );

      expect(result, isA<GenerationFailure>());
      expect(
        (result as GenerationFailure).reason,
        GenerationFailureReason.timedOut,
      );
      expect(result.attempts, 0);
      expect(result.searchNodes, 0);
    });

    test('records search nodes on success', () {
      final result = SudokuGenerator().generate(
        seed: 1,
        config: GenerationConfig(
          difficulty: DifficultyLevel.easy,
          timeLimit: const Duration(seconds: 30),
        ),
      );

      expect(result, isA<GenerationSuccess>());
      expect((result as GenerationSuccess).searchNodes, greaterThan(0));
    });
  });
}

final class _ExhaustedBudget implements SearchBudget {
  const _ExhaustedBudget();

  @override
  bool get isExhausted => true;

  @override
  SearchBudgetExhaustion get exhaustion => SearchBudgetExhaustion.time;

  @override
  int get consumedNodes => 0;

  @override
  Duration get elapsed => Duration.zero;

  @override
  void consumeNodes(int count) {}
}

final class _FixedTimer implements GenerationTimer {
  const _FixedTimer(this.elapsed);

  @override
  final Duration elapsed;
}

final class _StalledLogicalSolver extends LogicalSolver {
  const _StalledLogicalSolver();

  @override
  LogicalSolveOutcome solveBounded(SudokuBoard board, {SearchBudget? budget}) {
    return LogicalSolveCompleted(
      LogicalSolveResult(
        board: board,
        solved: false,
        hasContradiction: false,
        steps: const [],
      ),
    );
  }
}

final class _AbortingSolutionSolver extends SudokuSolver {
  const _AbortingSolutionSolver();

  @override
  SolutionCountResult countSolutionsBounded(
    SudokuBoard board, {
    int limit = 2,
    SearchBudget? budget,
  }) {
    return const SolutionSearchAborted();
  }
}
