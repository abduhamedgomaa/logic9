import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/board_codec.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/generator.dart';

import '../../fixtures/generation_seeds.dart';

const Duration _timeLimit = Duration(seconds: 30);

void main() {
  for (final difficulty in DifficultyLevel.values) {
    test(
      '${difficulty.name} fast seed sample is statistically diverse',
      () {
        final report = _measure(difficulty, fastDiversitySeeds);
        final threshold = (fastDiversitySeeds.length * 0.95).ceil();
        final reason = report.describe(threshold: threshold);

        expect(report.successCount, fastDiversitySeeds.length, reason: reason);
        expect(report.distinctCount, greaterThanOrEqualTo(2), reason: reason);
        expect(
          report.distinctCount,
          greaterThanOrEqualTo(threshold),
          reason: reason,
        );
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}

_DiversityReport _measure(DifficultyLevel difficulty, List<int> seeds) {
  final generator = SudokuGenerator();
  final identities = <String, List<int>>{};
  final solutions = <String, String>{};
  final failures = <String>[];

  for (final seed in seeds) {
    final result = generator.generate(
      seed: seed,
      config: GenerationConfig(
        difficulty: difficulty,
        maxAttempts: 100,
        timeLimit: _timeLimit,
      ),
    );

    if (result case GenerationSuccess()) {
      final identity = BoardCodec.encodeBoard(result.puzzle.puzzle);
      identities.putIfAbsent(identity, () => <int>[]).add(seed);
      solutions[identity] = BoardCodec.encodeBoard(result.puzzle.solution);
    } else if (result case GenerationFailure()) {
      failures.add(
        'seed=$seed reason=${result.reason.name} attempts=${result.attempts}',
      );
    }
  }

  return _DiversityReport(
    difficulty: difficulty,
    identities: identities,
    solutions: solutions,
    failures: failures,
  );
}

final class _DiversityReport {
  _DiversityReport({
    required this.difficulty,
    required this.identities,
    required this.solutions,
    required this.failures,
  });

  final DifficultyLevel difficulty;

  /// Puzzle identity to the seeds that produced it.
  final Map<String, List<int>> identities;

  /// Puzzle identity to the solution that generated it.
  final Map<String, String> solutions;

  final List<String> failures;

  int get successCount {
    return identities.values.fold(0, (total, seeds) => total + seeds.length);
  }

  int get distinctCount => identities.length;

  List<String> get duplicateDetails {
    return [
      for (final entry in identities.entries)
        if (entry.value.length > 1)
          'puzzle=${entry.key.substring(0, 27)}... '
              'solution=${solutions[entry.key]!.substring(0, 27)}... '
              'seeds=${entry.value.join(', ')}',
    ];
  }

  String describe({required int threshold}) {
    final duplicates = duplicateDetails.isEmpty
        ? 'none'
        : duplicateDetails.join('; ');
    final failureDetails = failures.isEmpty ? 'none' : failures.join('; ');

    return '${difficulty.name}: $successCount successful, $distinctCount '
        'distinct (required $threshold, at least 2). '
        'Duplicate puzzles: $duplicates. Failures: $failureDetails.';
  }
}
