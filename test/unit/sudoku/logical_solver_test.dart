import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/logical_solver.dart';
import 'package:logic9/domain/sudoku/techniques.dart';

import '../../fixtures/sudoku_puzzles.dart';

void main() {
  const solver = LogicalSolver();

  group('LogicalSolver', () {
    test('solves the Easy fixture with Tier 1 only', () {
      final result = solver.solve(easyPuzzleBoard());

      expect(result.solved, isTrue);
      expect(result.hasContradiction, isFalse);
      expect(result.remainingEmptyCells, 0);
      expect(result.usedTiers, {TechniqueTier.tier1});
      expect(
        result.usedTechniques.every(
          (technique) =>
              technique == SolvingTechnique.nakedSingle ||
              technique == SolvingTechnique.hiddenSingle,
        ),
        isTrue,
      );
      expect(result.steps, isNotEmpty);
    });

    test('solves the Medium fixture with Tier 2 and no Tier 3', () {
      final result = solver.solve(mediumPuzzleBoard());

      expect(result.solved, isTrue);
      expect(result.hasContradiction, isFalse);
      expect(result.remainingEmptyCells, 0);
      expect(result.usedTiers, contains(TechniqueTier.tier2));
      expect(result.usedTiers, isNot(contains(TechniqueTier.tier3)));
      expect(
        result.usedTechniques.any(
          (technique) => technique.tier == TechniqueTier.tier2,
        ),
        isTrue,
      );
    });

    test('solves the X-Wing fixture with Tier 3 and no search', () {
      final result = solver.solve(hardXWingBoard());

      expect(result.solved, isTrue);
      expect(result.hasContradiction, isFalse);
      expect(result.remainingEmptyCells, 0);
      expect(result.usedTiers, contains(TechniqueTier.tier3));
      expect(result.usedTechniques, contains(SolvingTechnique.xWing));
      expect(result.applicationCounts[SolvingTechnique.xWing], 1);
    });

    test('stops on an Expert fixture without claiming a solution', () {
      final result = solver.solve(expertPuzzleBoard());

      expect(result.solved, isFalse);
      expect(result.hasContradiction, isFalse);
      expect(result.remainingEmptyCells, greaterThan(0));
      expect(result.usedTiers, isNot(contains(TechniqueTier.tier3)));
    });

    test('stops on an Expert fixture that already used Tier 3', () {
      final result = solver.solve(expertTier3PuzzleBoard());

      expect(result.solved, isFalse);
      expect(result.hasContradiction, isFalse);
      expect(result.remainingEmptyCells, greaterThan(0));
      expect(result.usedTiers, contains(TechniqueTier.tier3));
      expect(result.usedTechniques, contains(SolvingTechnique.xWing));
    });

    test('reports a contradiction when an empty cell has no candidates', () {
      final result = solver.solve(noSolutionBoard());

      expect(result.solved, isFalse);
      expect(result.hasContradiction, isTrue);
      expect(result.steps, isEmpty);
      expect(result.remainingEmptyCells, greaterThan(0));
    });

    test('returns a solved result with no steps for a solved board', () {
      final result = solver.solve(classicSolutionBoard());

      expect(result.solved, isTrue);
      expect(result.hasContradiction, isFalse);
      expect(result.steps, isEmpty);
      expect(result.usedTiers, isEmpty);
      expect(result.remainingEmptyCells, 0);
    });

    test('records application counts that add up to the step count', () {
      final result = solver.solve(hardXWingBoard());
      final total = result.applicationCounts.values.fold<int>(
        0,
        (sum, count) => sum + count,
      );

      expect(total, result.steps.length);
    });

    test('does not mutate the input board', () {
      final board = hardXWingBoard();
      final valuesBefore = List<int>.of(board.values);
      final givensBefore = List<bool>.of(board.givens);

      solver.solve(board);

      expect(board.values, valuesBefore);
      expect(board.givens, givensBefore);
    });

    test('is deterministic across repeated solves', () {
      final first = solver.solve(hardXWingBoard());
      final second = solver.solve(hardXWingBoard());

      expect(second.solved, first.solved);
      expect(second.remainingEmptyCells, first.remainingEmptyCells);
      expect(second.board.values, first.board.values);
      expect(
        second.steps.map((step) => step.technique).toList(),
        first.steps.map((step) => step.technique).toList(),
      );
    });

    test(
      'copies the candidate grid instead of mutating the calculator cache',
      () {
        final board = hardXWingBoard();

        final first = solver.solve(board);
        final second = solver.solve(board);

        expect(second.solved, first.solved);
        expect(second.board.values, first.board.values);
      },
    );

    test('exposes immutable step lists', () {
      final result = solver.solve(mediumPuzzleBoard());

      expect(
        () => result.steps.add(
          const PlacementStep(
            technique: SolvingTechnique.nakedSingle,
            cellIndex: 0,
            digit: 1,
          ),
        ),
        throwsUnsupportedError,
      );
      expect(
        () => result.usedTechniques.add(SolvingTechnique.xWing),
        throwsUnsupportedError,
      );
      expect(
        () => result.applicationCounts[SolvingTechnique.xWing] = 1,
        throwsUnsupportedError,
      );
    });
  });
}
