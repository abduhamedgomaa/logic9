import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/classifier.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/generator.dart';
import 'package:logic9/domain/sudoku/logical_solver.dart';
import 'package:logic9/domain/sudoku/search_budget.dart';
import 'package:logic9/domain/sudoku/solver.dart';
import 'package:logic9/domain/sudoku/techniques.dart';
import 'package:logic9/domain/sudoku/validator.dart';

const int _seed = 1;
const Duration _timeLimit = Duration(seconds: 30);

GenerationConfig _config(
  DifficultyLevel difficulty, {
  int maxAttempts = 100,
  int maxSearchSteps = 20000,
  Duration timeLimit = _timeLimit,
}) {
  return GenerationConfig(
    difficulty: difficulty,
    maxAttempts: maxAttempts,
    timeLimit: timeLimit,
    maxSearchSteps: maxSearchSteps,
  );
}

GenerationSuccess _generate(
  SudokuGenerator generator,
  DifficultyLevel difficulty, {
  int seed = _seed,
  Duration timeLimit = _timeLimit,
}) {
  final result = generator.generate(
    seed: seed,
    config: _config(difficulty, timeLimit: timeLimit),
  );

  expect(
    result,
    isA<GenerationSuccess>(),
    reason: 'Generation failed for ${difficulty.name} with seed $seed: $result',
  );
  return result as GenerationSuccess;
}

ClassifiedPuzzle _classify(SudokuBoard board) {
  final result = const DifficultyClassifier().classify(board);
  expect(result, isA<ClassifiedPuzzle>());
  return result as ClassifiedPuzzle;
}

void main() {
  late Map<DifficultyLevel, GenerationSuccess> generated;

  setUpAll(() {
    generated = {
      for (final difficulty in DifficultyLevel.values)
        difficulty: _generate(SudokuGenerator(), difficulty),
    };
  });

  group('Generated puzzle invariants', () {
    for (final difficulty in DifficultyLevel.values) {
      test('${difficulty.name} has a valid, unique puzzle and solution', () {
        final result = generated[difficulty]!;
        final puzzle = result.puzzle;

        expect(puzzle.difficulty, difficulty);
        expect(puzzle.seed, _seed);
        expect(puzzle.clueCount, puzzle.puzzle.givenCount);
        expect(
          difficulty.allowsClueCount(puzzle.clueCount),
          isTrue,
          reason:
              '${difficulty.name} clue count ${puzzle.clueCount} must be in '
              '${difficulty.minClueCount}..${difficulty.maxClueCount}.',
        );
        expect(puzzle.puzzle.givenCount, puzzle.puzzle.filledCellCount);
        expect(puzzle.solution.givenCount, 0);
        expect(puzzle.solution.filledCellCount, 81);

        expect(const SudokuValidator().validate(puzzle.puzzle).isValid, isTrue);
        expect(
          const SudokuValidator().validate(puzzle.solution).isSolved,
          isTrue,
        );

        for (var index = 0; index < 81; index++) {
          if (puzzle.puzzle.isGivenAt(index)) {
            expect(
              puzzle.puzzle.valueAt(index),
              puzzle.solution.valueAt(index),
              reason: 'Given at $index must match the solution.',
            );
          } else {
            expect(
              puzzle.puzzle.valueAt(index),
              0,
              reason: 'A non-given cell must be empty in the puzzle.',
            );
          }
        }

        const solver = SudokuSolver();
        expect(solver.countSolutions(puzzle.puzzle, limit: 2), 1);
        final outcome = solver.solve(puzzle.puzzle);
        expect(outcome, isA<UniqueSolutionResult>());
        expect(
          (outcome as UniqueSolutionResult).solution.values,
          puzzle.solution.values,
        );
      });

      test('${difficulty.name} is classified as requested', () {
        final puzzle = generated[difficulty]!.puzzle;
        final classification = _classify(puzzle.puzzle);

        expect(classification.level, difficulty);
        expect(classification.clueCount, puzzle.clueCount);
        expect(
          classification.solvedLogically,
          difficulty != DifficultyLevel.expert,
        );
      });
    }

    test('records generator and classifier versions', () {
      for (final difficulty in DifficultyLevel.values) {
        final puzzle = generated[difficulty]!.puzzle;

        expect(puzzle.generatorVersion, SudokuGenerator.generatorVersion);
        expect(puzzle.classifierVersion, DifficultyClassifier.currentVersion);
        expect(SudokuGenerator.generatorVersion, 1);
        expect(DifficultyClassifier.currentVersion, 1);
      }
    });

    test('records a positive attempt count and a non-negative duration', () {
      for (final difficulty in DifficultyLevel.values) {
        final result = generated[difficulty]!;

        expect(result.attempts, greaterThanOrEqualTo(1));
        expect(result.elapsed, greaterThanOrEqualTo(Duration.zero));
        expect(result.searchNodes, greaterThan(0));
      }
    });
  });

  group('Level technique requirements', () {
    test('Easy uses Tier 1 only', () {
      final logical = _classify(
        generated[DifficultyLevel.easy]!.puzzle.puzzle,
      ).logicalResult;

      expect(logical.solved, isTrue);
      expect(logical.usedTiers, {TechniqueTier.tier1});
    });

    test('Medium uses Tier 2 and never Tier 3', () {
      final logical = _classify(
        generated[DifficultyLevel.medium]!.puzzle.puzzle,
      ).logicalResult;

      expect(logical.solved, isTrue);
      expect(logical.usedTiers, contains(TechniqueTier.tier2));
      expect(logical.usedTiers, isNot(contains(TechniqueTier.tier3)));
    });

    test('Hard uses Tier 3 and is solved logically', () {
      final logical = _classify(
        generated[DifficultyLevel.hard]!.puzzle.puzzle,
      ).logicalResult;

      expect(logical.solved, isTrue);
      expect(logical.usedTiers, contains(TechniqueTier.tier3));
    });

    test('Expert stalls after Tier 3 but remains uniquely solvable', () {
      final puzzle = generated[DifficultyLevel.expert]!.puzzle;
      final logical = _classify(puzzle.puzzle).logicalResult;

      expect(logical.solved, isFalse);
      expect(logical.hasContradiction, isFalse);
      expect(logical.remainingEmptyCells, greaterThan(0));
      expect(const SudokuSolver().countSolutions(puzzle.puzzle, limit: 2), 1);
    });
  });

  group('Determinism', () {
    test('the same seed is identical across independent generators', () {
      for (final difficulty in DifficultyLevel.values) {
        final first = _generate(SudokuGenerator(), difficulty);
        final second = _generate(SudokuGenerator(), difficulty);

        expect(second.puzzle.puzzle.values, first.puzzle.puzzle.values);
        expect(second.puzzle.puzzle.givens, first.puzzle.puzzle.givens);
        expect(second.puzzle.solution.values, first.puzzle.solution.values);
        expect(second.puzzle.clueCount, first.puzzle.clueCount);
        expect(second.puzzle.difficulty, first.puzzle.difficulty);
        expect(second.puzzle.seed, first.puzzle.seed);
        expect(second.puzzle.generatorVersion, first.puzzle.generatorVersion);
        expect(second.puzzle.classifierVersion, first.puzzle.classifierVersion);
        expect(second.attempts, first.attempts);
      }
    });

    test('repeated calls on one generator do not share PRNG state', () {
      final generator = SudokuGenerator();
      final first = _generate(generator, DifficultyLevel.medium);
      final second = _generate(generator, DifficultyLevel.medium);

      expect(second.puzzle.puzzle.values, first.puzzle.puzzle.values);
      expect(second.puzzle.solution.values, first.puzzle.solution.values);
      expect(second.attempts, first.attempts);
    });
  });

  group('Typed generation failures', () {
    test('reports attemptsExhausted when the level never matches', () {
      final generator = SudokuGenerator(
        classifier: const _WrongLevelClassifier(DifficultyLevel.medium),
        timerFactory: () => const _FixedTimer(Duration.zero),
      );

      final result = generator.generate(
        seed: 42,
        config: _config(DifficultyLevel.easy, maxAttempts: 2),
      );

      expect(result, isA<GenerationFailure>());
      final failure = result as GenerationFailure;
      expect(failure.reason, GenerationFailureReason.attemptsExhausted);
      expect(failure.requestedDifficulty, DifficultyLevel.easy);
      expect(failure.seed, 42);
      expect(failure.attempts, 2);
      expect(failure.elapsed, Duration.zero);
    });

    test('stops exactly at a one-attempt budget', () {
      final generator = SudokuGenerator(
        classifier: const _WrongLevelClassifier(DifficultyLevel.medium),
        timerFactory: () => const _FixedTimer(Duration.zero),
      );

      final result = generator.generate(
        seed: 7,
        config: _config(DifficultyLevel.easy, maxAttempts: 1),
      );

      expect(result, isA<GenerationFailure>());
      final failure = result as GenerationFailure;
      expect(failure.reason, GenerationFailureReason.attemptsExhausted);
      expect(failure.attempts, 1);
    });

    test('reports timedOut before the first attempt at the limit', () {
      final generator = SudokuGenerator(
        timerFactory: () => const _FixedTimer(Duration(seconds: 10)),
      );

      final result = generator.generate(
        seed: 9,
        config: _config(
          DifficultyLevel.expert,
          maxAttempts: 100,
          timeLimit: const Duration(seconds: 10),
        ),
      );

      expect(result, isA<GenerationFailure>());
      final failure = result as GenerationFailure;
      expect(failure.reason, GenerationFailureReason.timedOut);
      expect(failure.requestedDifficulty, DifficultyLevel.expert);
      expect(failure.seed, 9);
      expect(failure.attempts, 0);
      expect(failure.elapsed, const Duration(seconds: 10));
    });

    test('reports timedOut after an attempt crosses the limit', () {
      final generator = SudokuGenerator(
        timerFactory: () => _SequenceTimer(const [
          Duration.zero,
          Duration.zero,
          Duration(seconds: 11),
        ]),
      );

      final result = generator.generate(
        seed: 11,
        config: _config(
          DifficultyLevel.easy,
          maxAttempts: 5,
          timeLimit: const Duration(seconds: 10),
        ),
      );

      expect(result, isA<GenerationFailure>());
      final failure = result as GenerationFailure;
      expect(failure.reason, GenerationFailureReason.timedOut);
      expect(failure.requestedDifficulty, DifficultyLevel.easy);
      expect(failure.seed, 11);
      expect(failure.attempts, 1);
      expect(failure.elapsed, const Duration(seconds: 11));
    });
  });

  group('GenerationConfig budgets', () {
    test('accepts the smallest positive budgets', () {
      final config = GenerationConfig(
        difficulty: DifficultyLevel.easy,
        maxAttempts: 1,
        timeLimit: const Duration(microseconds: 1),
        maxSearchSteps: 1,
      );

      expect(config.maxAttempts, 1);
      expect(config.timeLimit, const Duration(microseconds: 1));
      expect(config.maxSearchSteps, 1);
    });

    test('uses the documented defaults', () {
      final config = GenerationConfig(difficulty: DifficultyLevel.medium);

      expect(config.maxAttempts, 100);
      expect(config.timeLimit, const Duration(seconds: 10));
      expect(config.maxSearchSteps, 20000);
      expect(config.maxSearchNodes, isNull);
    });

    test('rejects a non-positive attempt budget', () {
      expect(
        () =>
            GenerationConfig(difficulty: DifficultyLevel.easy, maxAttempts: 0),
        throwsArgumentError,
      );
    });

    test('rejects a non-positive time budget', () {
      expect(
        () => GenerationConfig(
          difficulty: DifficultyLevel.easy,
          timeLimit: Duration.zero,
        ),
        throwsArgumentError,
      );
      expect(
        () => GenerationConfig(
          difficulty: DifficultyLevel.easy,
          timeLimit: const Duration(microseconds: -1),
        ),
        throwsArgumentError,
      );
    });

    test('rejects a non-positive search-step budget', () {
      expect(
        () => GenerationConfig(
          difficulty: DifficultyLevel.hard,
          maxSearchSteps: 0,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a non-positive node budget', () {
      expect(
        () => GenerationConfig(
          difficulty: DifficultyLevel.hard,
          maxSearchNodes: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => GenerationConfig(
          difficulty: DifficultyLevel.hard,
          maxSearchNodes: -1,
        ),
        throwsArgumentError,
      );
    });

    test('direct-dig levels ignore the search-step budget', () {
      for (final difficulty in const [
        DifficultyLevel.easy,
        DifficultyLevel.expert,
      ]) {
        final result = SudokuGenerator().generate(
          seed: 3,
          config: _config(difficulty, maxSearchSteps: 1),
        );

        expect(result, isA<GenerationSuccess>());
        final puzzle = (result as GenerationSuccess).puzzle;
        expect(puzzle.difficulty, difficulty);
        expect(difficulty.allowsClueCount(puzzle.clueCount), isTrue);
      }
    });

    test(
      'Medium generation succeeds for the nightly regression seeds',
      () {
        for (final seed in const [1068, 1164]) {
          final result = _generate(
            SudokuGenerator(),
            DifficultyLevel.medium,
            seed: seed,
          );

          expect(
            result.puzzle.clueCount,
            allOf(
              greaterThanOrEqualTo(DifficultyLevel.medium.minClueCount),
              lessThanOrEqualTo(DifficultyLevel.medium.maxClueCount),
            ),
            reason: 'Medium seed $seed must stay in the clue range.',
          );
          final classification = _classify(result.puzzle.puzzle);
          expect(classification.level, DifficultyLevel.medium);
          expect(
            classification.logicalResult.usedTiers,
            contains(TechniqueTier.tier2),
          );
          expect(
            classification.logicalResult.usedTiers,
            isNot(contains(TechniqueTier.tier3)),
          );
        }
      },
      timeout: const Timeout(Duration(minutes: 1)),
    );
  });

  group('Hard generation performance', () {
    test(
      'benchmark seeds stay inside the performance budget',
      () {
        final stopwatch = Stopwatch()..start();

        for (final seed in const [1, 2, 3, 4, 5]) {
          final result = _generate(
            SudokuGenerator(),
            DifficultyLevel.hard,
            seed: seed,
          );

          expect(
            result.puzzle.clueCount,
            allOf(
              greaterThanOrEqualTo(DifficultyLevel.hard.minClueCount),
              lessThanOrEqualTo(DifficultyLevel.hard.maxClueCount),
            ),
          );
          expect(_classify(result.puzzle.puzzle).level, DifficultyLevel.hard);
        }

        stopwatch.stop();
        expect(
          stopwatch.elapsed,
          lessThan(const Duration(seconds: 30)),
          reason: 'Hard generation took ${stopwatch.elapsed}.',
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });
}

final class _WrongLevelClassifier implements PuzzleClassifier {
  const _WrongLevelClassifier(this.level);

  final DifficultyLevel level;

  @override
  int get version => 99;

  @override
  ClassificationResult classify(SudokuBoard board, {SearchBudget? budget}) {
    return ClassifiedPuzzle(
      level: level,
      logicalResult: LogicalSolveResult(
        board: board,
        solved: true,
        hasContradiction: false,
        steps: const [],
      ),
      clueCount: board.givenCount,
    );
  }
}

final class _FixedTimer implements GenerationTimer {
  const _FixedTimer(this.elapsed);

  @override
  final Duration elapsed;
}

final class _SequenceTimer implements GenerationTimer {
  _SequenceTimer(this._values);

  final List<Duration> _values;
  int _index = 0;

  @override
  Duration get elapsed {
    final value = _values[_index];
    if (_index < _values.length - 1) {
      _index++;
    }
    return value;
  }
}
