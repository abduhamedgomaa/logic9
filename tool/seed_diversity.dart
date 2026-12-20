import 'dart:io';

import 'package:logic9/domain/sudoku/board_codec.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/generator.dart';

import '../test/fixtures/generation_seeds.dart';

const String _usage =
    'Usage: dart run tool/seed_diversity.dart '
    '[--seeds=200] [--base=1001] [--difficulty=easy|medium|hard|expert]';

void main(List<String> arguments) {
  var seedCount = nightlyDiversitySeedCount;
  var seedBase = nightlyDiversitySeedBase;
  DifficultyLevel? onlyDifficulty;

  for (final argument in arguments) {
    if (argument == '--help' || argument == '-h') {
      stdout.writeln(_usage);
      return;
    }

    if (argument.startsWith('--seeds=')) {
      final value = argument.substring('--seeds='.length);
      seedCount = int.tryParse(value) ?? 0;
      if (seedCount < 1) {
        _exitWithUsage('The seed count must be a positive integer.');
      }
      continue;
    }

    if (argument.startsWith('--base=')) {
      final value = argument.substring('--base='.length);
      seedBase = int.tryParse(value) ?? -1;
      if (seedBase < 0) {
        _exitWithUsage('The seed base must be a non-negative integer.');
      }
      continue;
    }

    if (argument.startsWith('--difficulty=')) {
      final value = argument.substring('--difficulty='.length);
      final matches = DifficultyLevel.values
          .where((level) => level.name == value)
          .toList();
      if (matches.isEmpty) {
        _exitWithUsage('Unknown difficulty "$value".');
      }
      onlyDifficulty = matches.single;
      continue;
    }

    _exitWithUsage('Unknown argument "$argument".');
  }

  final seeds = nightlyDiversitySeeds(base: seedBase, count: seedCount);
  final threshold = (seedCount * 0.95).ceil();
  final difficulties = onlyDifficulty == null
      ? DifficultyLevel.values
      : [onlyDifficulty];

  stdout.writeln(
    'Seed diversity: ${seeds.length} seeds per difficulty, '
    'base $seedBase, threshold $threshold distinct puzzles.',
  );

  var failed = false;
  for (final difficulty in difficulties) {
    final report = _measure(difficulty, seeds);
    stdout.writeln('');
    stdout.writeln('--- ${difficulty.name} ---');
    stdout.writeln(
      'successful=${report.successCount}/${seeds.length} '
      'distinct=${report.distinctCount}',
    );

    for (final duplicate in report.duplicates) {
      stdout.writeln('duplicate: $duplicate');
    }
    for (final failure in report.failures) {
      stdout.writeln('failure: $failure');
    }

    final passed =
        report.successCount == seeds.length &&
        report.distinctCount >= 2 &&
        report.distinctCount >= threshold;
    stdout.writeln(passed ? 'result: PASS' : 'result: FAIL');
    if (!passed) {
      failed = true;
    }
  }

  if (failed) {
    exitCode = 1;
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
        timeLimit: const Duration(seconds: 30),
      ),
    );

    if (result case GenerationSuccess()) {
      final identity = BoardCodec.encodeBoard(result.puzzle.puzzle);
      identities.putIfAbsent(identity, () => <int>[]).add(seed);
      solutions[identity] = BoardCodec.encodeBoard(result.puzzle.solution);
    } else if (result case GenerationFailure()) {
      failures.add(
        'seed=$seed reason=${result.reason.name} '
        'attempts=${result.attempts} nodes=${result.searchNodes}',
      );
    }
  }

  return _DiversityReport(
    identities: identities,
    solutions: solutions,
    failures: failures,
  );
}

final class _DiversityReport {
  _DiversityReport({
    required this.identities,
    required this.solutions,
    required this.failures,
  });

  final Map<String, List<int>> identities;
  final Map<String, String> solutions;
  final List<String> failures;

  int get successCount {
    return identities.values.fold(0, (total, seeds) => total + seeds.length);
  }

  int get distinctCount => identities.length;

  List<String> get duplicates {
    return [
      for (final entry in identities.entries)
        if (entry.value.length > 1)
          'puzzle=${entry.key.substring(0, 27)}... '
              'solution=${solutions[entry.key]!.substring(0, 27)}... '
              'seeds=${entry.value.join(', ')}',
    ];
  }
}

Never _exitWithUsage(String message) {
  stderr.writeln(message);
  stderr.writeln(_usage);
  exit(64);
}
