import 'board.dart';
import 'board_geometry.dart';
import 'classifier.dart';
import 'difficulty.dart';
import 'generation_timer.dart';
import 'logical_solver.dart';
import 'rng.dart';
import 'search_budget.dart';
import 'solver.dart';
import 'techniques.dart';
import 'validator.dart';

export 'generation_timer.dart';

final class GenerationConfig {
  GenerationConfig({
    required this.difficulty,
    this.maxAttempts = 100,
    this.timeLimit = const Duration(seconds: 10),
    this.maxSearchSteps = 20000,
    this.maxSearchNodes,
  }) {
    if (maxAttempts < 1) {
      throw ArgumentError.value(
        maxAttempts,
        'maxAttempts',
        'The attempt limit must be positive.',
      );
    }
    if (timeLimit.inMicroseconds <= 0) {
      throw ArgumentError.value(
        timeLimit,
        'timeLimit',
        'The time limit must be positive.',
      );
    }
    if (maxSearchSteps < 1) {
      throw ArgumentError.value(
        maxSearchSteps,
        'maxSearchSteps',
        'The search-step limit must be positive.',
      );
    }
    if (maxSearchNodes != null && maxSearchNodes! < 1) {
      throw ArgumentError.value(
        maxSearchNodes,
        'maxSearchNodes',
        'The node limit must be positive when provided.',
      );
    }
  }

  final DifficultyLevel difficulty;
  final int maxAttempts;
  final Duration timeLimit;

  /// Per-attempt local-search budget used by the Medium and Hard strategies.
  ///
  /// Easy and Expert use direct clue removal and ignore this value.
  final int maxSearchSteps;

  /// Deterministic node budget for the whole call.
  ///
  /// Null disables the cap. It stays null until calibration on the hardest
  /// seeds establishes a safe production value; [GenerationSuccess.searchNodes]
  /// and [GenerationFailure.searchNodes] provide the measurements.
  final int? maxSearchNodes;
}

final class GeneratedPuzzle {
  GeneratedPuzzle({
    required this.puzzle,
    required this.solution,
    required this.difficulty,
    required this.seed,
    required this.generatorVersion,
    required this.classifierVersion,
  }) : clueCount = puzzle.givenCount;

  final SudokuBoard puzzle;
  final SudokuBoard solution;
  final DifficultyLevel difficulty;
  final int clueCount;
  final int seed;
  final int generatorVersion;
  final int classifierVersion;

  @override
  String toString() {
    return 'GeneratedPuzzle(${difficulty.name}, clues: $clueCount, seed: $seed)';
  }
}

sealed class GenerationResult {
  const GenerationResult();
}

final class GenerationSuccess extends GenerationResult {
  const GenerationSuccess({
    required this.puzzle,
    required this.attempts,
    required this.elapsed,
    this.searchNodes = 0,
  });

  final GeneratedPuzzle puzzle;
  final int attempts;
  final Duration elapsed;

  /// Backtracking nodes consumed by the whole call.
  final int searchNodes;
}

enum GenerationFailureReason {
  attemptsExhausted,
  timedOut,
  searchBudgetExhausted,
}

final class GenerationFailure extends GenerationResult {
  const GenerationFailure({
    required this.reason,
    required this.requestedDifficulty,
    required this.seed,
    required this.attempts,
    required this.elapsed,
    this.searchNodes = 0,
  });

  final GenerationFailureReason reason;
  final DifficultyLevel requestedDifficulty;
  final int seed;
  final int attempts;
  final Duration elapsed;

  /// Backtracking nodes consumed before the call stopped.
  final int searchNodes;
}

class SudokuGenerator {
  SudokuGenerator({
    PuzzleClassifier? classifier,
    GenerationTimer Function()? timerFactory,
  }) : _classifier = classifier ?? const DifficultyClassifier(),
       _timerFactory = timerFactory ?? SystemGenerationTimer.new;

  static const int generatorVersion = 1;
  static const int rngVersion = 1;
  static const SudokuSolver _solver = SudokuSolver();

  final PuzzleClassifier _classifier;
  final GenerationTimer Function() _timerFactory;
  final LogicalSolver _logicalSolver = const LogicalSolver();

  GenerationResult generate({
    required int seed,
    required GenerationConfig config,
  }) {
    final timer = _timerFactory();
    final budget = GenerationSearchBudget(
      timer,
      timeLimit: config.timeLimit,
      maxNodes: config.maxSearchNodes,
    );
    final rng = XorShift32(seed);
    var attempts = 0;

    while (attempts < config.maxAttempts) {
      if (budget.isExhausted) {
        return _failure(
          reason: _budgetFailureReason(budget),
          config: config,
          seed: seed,
          attempts: attempts,
          budget: budget,
        );
      }

      attempts++;
      final candidate = switch (config.difficulty) {
        DifficultyLevel.medium => _tryMediumAttempt(config, rng, budget, seed),
        DifficultyLevel.hard => _tryHardAttempt(config, rng, budget, seed),
        _ => _tryDigAttempt(config, rng, budget, seed),
      };
      if (candidate != null && !budget.isExhausted) {
        return GenerationSuccess(
          puzzle: candidate,
          attempts: attempts,
          elapsed: budget.elapsed,
          searchNodes: budget.consumedNodes,
        );
      }

      if (budget.isExhausted) {
        return _failure(
          reason: _budgetFailureReason(budget),
          config: config,
          seed: seed,
          attempts: attempts,
          budget: budget,
        );
      }
    }

    return _failure(
      reason: GenerationFailureReason.attemptsExhausted,
      config: config,
      seed: seed,
      attempts: attempts,
      budget: budget,
    );
  }

  GeneratedPuzzle? _tryDigAttempt(
    GenerationConfig config,
    XorShift32 rng,
    SearchBudget budget,
    int seed,
  ) {
    final solutionValues = _generateSolution(rng);
    final values = List<int>.of(solutionValues);
    final order = List<int>.generate(BoardGeometry.cellCount, (index) => index);
    rng.shuffle(order);

    var clueCount = BoardGeometry.cellCount;
    for (final index in order) {
      if (clueCount <= config.difficulty.minClueCount) {
        break;
      }
      if (budget.isExhausted) {
        return null;
      }

      final savedValue = values[index];
      values[index] = 0;
      final board = SudokuBoard.fromPuzzle(values);
      final countOutcome = _solver.countSolutionsBounded(
        board,
        limit: 2,
        budget: budget,
      );
      if (countOutcome is SolutionSearchAborted) {
        return null;
      }

      if ((countOutcome as SolutionCount).count != 1) {
        values[index] = savedValue;
        continue;
      }

      clueCount--;
      if (!config.difficulty.allowsClueCount(clueCount)) {
        continue;
      }

      final classification = _classifier.classify(board, budget: budget);
      if (classification is ClassificationAborted) {
        return null;
      }
      if (classification is ClassifiedPuzzle &&
          classification.level == config.difficulty) {
        return GeneratedPuzzle(
          puzzle: board,
          solution: SudokuBoard.fromValues(solutionValues),
          difficulty: classification.level,
          seed: seed,
          generatorVersion: generatorVersion,
          classifierVersion: _classifier.version,
        );
      }
    }

    return null;
  }

  /// Medium generation uses a seeded local search over clue sets.
  ///
  /// Direct digging can spend many attempts on solution grids where every
  /// 30–35-clue candidate is either Easy or Expert. A 32-clue unique puzzle is
  /// produced first, then clue swaps walk toward a state that uses Tier 2
  /// without Tier 3.
  GeneratedPuzzle? _tryMediumAttempt(
    GenerationConfig config,
    XorShift32 rng,
    SearchBudget budget,
    int seed,
  ) {
    final solutionValues = _generateSolution(rng);
    final values = List<int>.of(solutionValues);
    final order = List<int>.generate(BoardGeometry.cellCount, (index) => index);
    rng.shuffle(order);

    var clueCount = BoardGeometry.cellCount;
    for (final index in order) {
      if (clueCount <= config.difficulty.preferredClueCount) {
        break;
      }
      if (budget.isExhausted) {
        return null;
      }

      final savedValue = values[index];
      values[index] = 0;
      final countOutcome = _solver.countSolutionsBounded(
        SudokuBoard.fromPuzzle(values),
        limit: 2,
        budget: budget,
      );
      if (countOutcome is SolutionSearchAborted) {
        return null;
      }
      if ((countOutcome as SolutionCount).count != 1) {
        values[index] = savedValue;
        continue;
      }

      clueCount--;
      if (clueCount <= config.difficulty.maxClueCount) {
        final state = _walkState(values, budget);
        if (state == null) {
          return null;
        }
        if (state.level == _WalkLevel.medium) {
          final puzzle = _finishPuzzle(
            values: values,
            solutionValues: solutionValues,
            seed: seed,
            config: config,
            budget: budget,
          );
          if (puzzle != null) {
            return puzzle;
          }
        }
      }
    }

    if (clueCount != config.difficulty.preferredClueCount) {
      return null;
    }

    final givens = <int>[
      for (var index = 0; index < BoardGeometry.cellCount; index++)
        if (values[index] != 0) index,
    ];
    final empties = <int>[
      for (var index = 0; index < BoardGeometry.cellCount; index++)
        if (values[index] == 0) index,
    ];

    if (!_walkToTarget(
      values: values,
      solutionValues: solutionValues,
      givens: givens,
      empties: empties,
      config: config,
      rng: rng,
      budget: budget,
      target: _WalkLevel.medium,
    )) {
      return null;
    }

    return _finishPuzzle(
      values: values,
      solutionValues: solutionValues,
      seed: seed,
      config: config,
      budget: budget,
    );
  }

  /// Hard generation uses a seeded local search over clue sets.
  ///
  /// A 29-clue unique puzzle is produced first. The search then swaps one clue
  /// at a time, keeps only swaps that preserve uniqueness, and scores each
  /// state by how far the logical solver progresses. The score is highest for
  /// puzzles that use a Tier 3 technique and then still stall, so the walk
  /// climbs toward the Hard boundary instead of wandering through Easy puzzles.
  GeneratedPuzzle? _tryHardAttempt(
    GenerationConfig config,
    XorShift32 rng,
    SearchBudget budget,
    int seed,
  ) {
    final solutionValues = _generateSolution(rng);
    final values = List<int>.of(solutionValues);
    final order = List<int>.generate(BoardGeometry.cellCount, (index) => index);
    rng.shuffle(order);

    var clueCount = BoardGeometry.cellCount;
    for (final index in order) {
      if (clueCount <= 29) {
        break;
      }
      if (budget.isExhausted) {
        return null;
      }

      final savedValue = values[index];
      values[index] = 0;
      final countOutcome = _solver.countSolutionsBounded(
        SudokuBoard.fromPuzzle(values),
        limit: 2,
        budget: budget,
      );
      if (countOutcome is SolutionSearchAborted) {
        return null;
      }
      if ((countOutcome as SolutionCount).count != 1) {
        values[index] = savedValue;
        continue;
      }
      clueCount--;
    }

    if (clueCount != 29) {
      return null;
    }

    final givens = <int>[
      for (var index = 0; index < BoardGeometry.cellCount; index++)
        if (values[index] != 0) index,
    ];
    final empties = <int>[
      for (var index = 0; index < BoardGeometry.cellCount; index++)
        if (values[index] == 0) index,
    ];

    if (!_walkToTarget(
      values: values,
      solutionValues: solutionValues,
      givens: givens,
      empties: empties,
      config: config,
      rng: rng,
      budget: budget,
      target: _WalkLevel.hard,
    )) {
      return null;
    }

    _reduceHardClues(values, rng, budget, config);

    return _finishPuzzle(
      values: values,
      solutionValues: solutionValues,
      seed: seed,
      config: config,
      budget: budget,
    );
  }

  bool _walkToTarget({
    required List<int> values,
    required List<int> solutionValues,
    required List<int> givens,
    required List<int> empties,
    required GenerationConfig config,
    required XorShift32 rng,
    required SearchBudget budget,
    required _WalkLevel target,
  }) {
    final initial = _walkState(values, budget);
    if (initial == null) {
      return false;
    }
    var current = initial;
    if (current.level == target) {
      return true;
    }

    for (var step = 0; step < config.maxSearchSteps; step++) {
      if ((step & 0x1F) == 0 && budget.isExhausted) {
        return false;
      }

      final remove = givens[rng.nextInt(givens.length)];
      final add = empties[rng.nextInt(empties.length)];
      final swapped = List<int>.of(values);
      swapped[remove] = 0;
      swapped[add] = solutionValues[add];

      final countOutcome = _solver.countSolutionsBounded(
        SudokuBoard.fromPuzzle(swapped),
        limit: 2,
        budget: budget,
      );
      if (countOutcome is SolutionSearchAborted) {
        return false;
      }
      if ((countOutcome as SolutionCount).count != 1) {
        continue;
      }

      final candidate = _walkState(swapped, budget);
      if (candidate == null) {
        return false;
      }
      if (candidate.level == target) {
        values[remove] = 0;
        values[add] = solutionValues[add];
        return true;
      }

      final currentScore = current.scoreFor(target);
      final candidateScore = candidate.scoreFor(target);
      final accept =
          candidateScore >= currentScore ||
          rng.nextInt(currentScore + candidateScore + 1) < candidateScore;
      if (!accept) {
        continue;
      }

      values[remove] = 0;
      values[add] = solutionValues[add];
      _moveBetween(givens, empties, remove);
      _moveBetween(empties, givens, add);
      current = candidate;
    }

    return false;
  }

  GeneratedPuzzle? _finishPuzzle({
    required List<int> values,
    required List<int> solutionValues,
    required int seed,
    required GenerationConfig config,
    required SearchBudget budget,
  }) {
    final board = SudokuBoard.fromPuzzle(values);
    if (!config.difficulty.allowsClueCount(board.givenCount)) {
      return null;
    }
    final classification = _classifier.classify(board, budget: budget);
    if (classification is! ClassifiedPuzzle ||
        classification.level != config.difficulty) {
      return null;
    }

    return GeneratedPuzzle(
      puzzle: board,
      solution: SudokuBoard.fromValues(solutionValues),
      difficulty: classification.level,
      seed: seed,
      generatorVersion: generatorVersion,
      classifierVersion: _classifier.version,
    );
  }

  void _reduceHardClues(
    List<int> values,
    XorShift32 rng,
    SearchBudget budget,
    GenerationConfig config,
  ) {
    final order = <int>[
      for (var index = 0; index < BoardGeometry.cellCount; index++)
        if (values[index] != 0) index,
    ];
    rng.shuffle(order);

    var clueCount = order.length;
    for (final index in order) {
      if (clueCount <= config.difficulty.preferredClueCount) {
        break;
      }
      if (budget.isExhausted) {
        return;
      }

      final savedValue = values[index];
      values[index] = 0;
      final board = SudokuBoard.fromPuzzle(values);
      final countOutcome = _solver.countSolutionsBounded(
        board,
        limit: 2,
        budget: budget,
      );
      if (countOutcome is SolutionSearchAborted) {
        values[index] = savedValue;
        return;
      }
      if ((countOutcome as SolutionCount).count != 1) {
        values[index] = savedValue;
        continue;
      }

      final logicalOutcome = _logicalSolver.solveBounded(board, budget: budget);
      if (logicalOutcome is LogicalSolveAborted) {
        values[index] = savedValue;
        return;
      }
      final logical = (logicalOutcome as LogicalSolveCompleted).result;
      if (!logical.solved || !logical.usedTiers.contains(TechniqueTier.tier3)) {
        values[index] = savedValue;
        continue;
      }
      clueCount--;
    }
  }

  _WalkState? _walkState(List<int> values, SearchBudget budget) {
    final outcome = _logicalSolver.solveBounded(
      SudokuBoard.fromPuzzle(values),
      budget: budget,
    );
    if (outcome is LogicalSolveAborted) {
      return null;
    }
    final result = (outcome as LogicalSolveCompleted).result;
    final usedTier3 = result.usedTiers.contains(TechniqueTier.tier3);
    final usedTier2 = result.usedTiers.contains(TechniqueTier.tier2);

    if (result.solved) {
      if (usedTier3) {
        return const _WalkState(_WalkLevel.hard, 0);
      }
      if (usedTier2) {
        return const _WalkState(_WalkLevel.medium, 0);
      }
      return const _WalkState(_WalkLevel.easy, 0);
    }

    return _WalkState(
      usedTier3 ? _WalkLevel.expertWithTier3 : _WalkLevel.expert,
      result.remainingEmptyCells,
    );
  }

  void _moveBetween(List<int> from, List<int> to, int value) {
    final position = from.indexOf(value);
    final last = from.removeLast();
    if (position < from.length) {
      from[position] = last;
    }
    to.add(value);
  }

  List<int> _generateSolution(XorShift32 rng) {
    final base = List<int>.generate(BoardGeometry.cellCount, (index) {
      final row = index ~/ BoardGeometry.size;
      final column = index % BoardGeometry.size;
      return (row * 3 + row ~/ 3 + column) % 9;
    });

    final digits = rng.shuffled(List<int>.generate(9, (index) => index + 1));
    final bandOrder = rng.shuffled(const [0, 1, 2]);
    final rowsWithinBands = [
      for (var band = 0; band < 3; band++) rng.shuffled(const [0, 1, 2]),
    ];
    final stackOrder = rng.shuffled(const [0, 1, 2]);
    final columnsWithinStacks = [
      for (var stack = 0; stack < 3; stack++) rng.shuffled(const [0, 1, 2]),
    ];

    final rowOrder = <int>[];
    for (final band in bandOrder) {
      for (final row in rowsWithinBands[band]) {
        rowOrder.add(band * 3 + row);
      }
    }

    final columnOrder = <int>[];
    for (final stack in stackOrder) {
      for (final column in columnsWithinStacks[stack]) {
        columnOrder.add(stack * 3 + column);
      }
    }

    var values = List<int>.generate(BoardGeometry.cellCount, (index) {
      final row = rowOrder[index ~/ BoardGeometry.size];
      final column = columnOrder[index % BoardGeometry.size];
      return digits[base[row * BoardGeometry.size + column]];
    });

    if (rng.nextBool()) {
      values = List<int>.generate(BoardGeometry.cellCount, (index) {
        final row = index ~/ BoardGeometry.size;
        final column = index % BoardGeometry.size;
        return values[column * BoardGeometry.size + row];
      });
    }

    final validation = const SudokuValidator().validate(
      SudokuBoard.fromValues(values),
    );
    if (!validation.isSolved) {
      throw StateError('The generator produced an invalid solution grid.');
    }

    return values;
  }

  GenerationFailureReason _budgetFailureReason(SearchBudget budget) {
    return budget.exhaustion == SearchBudgetExhaustion.nodes
        ? GenerationFailureReason.searchBudgetExhausted
        : GenerationFailureReason.timedOut;
  }

  GenerationFailure _failure({
    required GenerationFailureReason reason,
    required GenerationConfig config,
    required int seed,
    required int attempts,
    required SearchBudget budget,
  }) {
    return GenerationFailure(
      reason: reason,
      requestedDifficulty: config.difficulty,
      seed: seed,
      attempts: attempts,
      elapsed: budget.elapsed,
      searchNodes: budget.consumedNodes,
    );
  }
}

enum _WalkLevel { easy, medium, hard, expert, expertWithTier3 }

final class _WalkState {
  const _WalkState(this.level, this.remainingEmptyCells);

  final _WalkLevel level;
  final int remainingEmptyCells;

  int scoreFor(_WalkLevel target) {
    if (level == target) {
      return 100000;
    }

    final filled = BoardGeometry.cellCount - remainingEmptyCells;
    return switch (target) {
      _WalkLevel.hard => switch (level) {
        _WalkLevel.hard => 100000,
        _WalkLevel.expertWithTier3 => 1000 + filled * 10,
        _WalkLevel.expert => 100 + filled * 10,
        _WalkLevel.medium => 10,
        _WalkLevel.easy => 0,
      },
      _WalkLevel.medium => switch (level) {
        _WalkLevel.medium => 100000,
        _WalkLevel.hard => 5000,
        _WalkLevel.easy => 1000,
        _WalkLevel.expertWithTier3 => 500 + filled * 10,
        _WalkLevel.expert => 100 + filled * 10,
      },
      _ => 0,
    };
  }
}
