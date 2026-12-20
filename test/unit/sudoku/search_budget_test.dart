import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/generation_timer.dart';
import 'package:logic9/domain/sudoku/search_budget.dart';

void main() {
  group('UnlimitedSearchBudget', () {
    test('never expires and reports no work', () {
      const budget = UnlimitedSearchBudget();

      budget.consumeNodes(1000);

      expect(budget.isExhausted, isFalse);
      expect(budget.exhaustion, SearchBudgetExhaustion.none);
      expect(budget.consumedNodes, 0);
      expect(budget.elapsed, Duration.zero);
    });

    test('rejects a negative node count', () {
      expect(
        () => const UnlimitedSearchBudget().consumeNodes(-1),
        throwsArgumentError,
      );
    });
  });

  group('GenerationSearchBudget', () {
    test('starts unexhausted and accumulates nodes', () {
      final budget = GenerationSearchBudget(
        const _FixedTimer(Duration.zero),
        timeLimit: const Duration(seconds: 10),
      );

      expect(budget.isExhausted, isFalse);
      expect(budget.exhaustion, SearchBudgetExhaustion.none);

      budget.consumeNodes(12);
      budget.consumeNodes(8);

      expect(budget.consumedNodes, 20);
      expect(budget.isExhausted, isFalse);
    });

    test('expires when the wall clock reaches the limit', () {
      final budget = GenerationSearchBudget(
        const _FixedTimer(Duration(seconds: 10)),
        timeLimit: const Duration(seconds: 10),
      );

      expect(budget.isExhausted, isTrue);
      expect(budget.exhaustion, SearchBudgetExhaustion.time);
      expect(budget.elapsed, const Duration(seconds: 10));
    });

    test('expires when the node cap is reached', () {
      final budget = GenerationSearchBudget(
        const _FixedTimer(Duration.zero),
        timeLimit: const Duration(seconds: 10),
        maxNodes: 10,
      );

      budget.consumeNodes(9);
      expect(budget.isExhausted, isFalse);

      budget.consumeNodes(1);
      expect(budget.isExhausted, isTrue);
      expect(budget.exhaustion, SearchBudgetExhaustion.nodes);
      expect(budget.consumedNodes, 10);
    });

    test('keeps the first exhaustion reason', () {
      final budget = GenerationSearchBudget(
        const _FixedTimer(Duration(seconds: 20)),
        timeLimit: const Duration(seconds: 10),
        maxNodes: 5,
      );

      expect(budget.isExhausted, isTrue);
      expect(budget.exhaustion, SearchBudgetExhaustion.time);

      budget.consumeNodes(10);
      expect(budget.isExhausted, isTrue);
      expect(budget.exhaustion, SearchBudgetExhaustion.time);
    });

    test('rejects non-positive time and node limits', () {
      expect(
        () => GenerationSearchBudget(
          const _FixedTimer(Duration.zero),
          timeLimit: Duration.zero,
        ),
        throwsArgumentError,
      );
      expect(
        () => GenerationSearchBudget(
          const _FixedTimer(Duration.zero),
          timeLimit: const Duration(seconds: 1),
          maxNodes: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => GenerationSearchBudget(
          const _FixedTimer(Duration.zero),
          timeLimit: const Duration(seconds: 1),
          maxNodes: -1,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a negative node count', () {
      final budget = GenerationSearchBudget(
        const _FixedTimer(Duration.zero),
        timeLimit: const Duration(seconds: 1),
      );

      expect(() => budget.consumeNodes(-1), throwsArgumentError);
    });
  });
}

final class _FixedTimer implements GenerationTimer {
  const _FixedTimer(this.elapsed);

  @override
  final Duration elapsed;
}
