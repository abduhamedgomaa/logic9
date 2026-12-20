import 'dart:io';

import 'package:logic9/domain/sudoku/board_codec.dart';
import 'package:logic9/domain/sudoku/classifier.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/generator.dart';

void main(List<String> arguments) {
  final seeds = arguments.isEmpty
      ? const [1, 2, 3, 4, 5]
      : arguments.map(int.parse).toList();
  final generator = SudokuGenerator();
  const classifier = DifficultyClassifier();
  var failed = false;

  for (final difficulty in DifficultyLevel.values) {
    stdout.writeln('--- ${difficulty.name} ---');
    var successCount = 0;
    var failureCount = 0;
    var mismatchCount = 0;
    var totalGenerationMicroseconds = 0;
    var totalClassificationMicroseconds = 0;
    var totalAttempts = 0;
    var totalSearchNodes = 0;
    var maxSearchNodes = 0;

    for (final seed in seeds) {
      final generationStopwatch = Stopwatch()..start();
      final result = generator.generate(
        seed: seed,
        config: GenerationConfig(
          difficulty: difficulty,
          maxAttempts: 100,
          timeLimit: const Duration(seconds: 30),
        ),
      );
      generationStopwatch.stop();
      totalGenerationMicroseconds += generationStopwatch.elapsedMicroseconds;

      if (result case GenerationSuccess()) {
        successCount++;
        totalAttempts += result.attempts;
        totalSearchNodes += result.searchNodes;
        if (result.searchNodes > maxSearchNodes) {
          maxSearchNodes = result.searchNodes;
        }

        final classificationStopwatch = Stopwatch()..start();
        final classification = classifier.classify(result.puzzle.puzzle);
        classificationStopwatch.stop();
        totalClassificationMicroseconds +=
            classificationStopwatch.elapsedMicroseconds;

        final level = classification is ClassifiedPuzzle
            ? classification.level.name
            : 'failure:${(classification as ClassificationFailure).reason.name}';
        final tiers = classification is ClassifiedPuzzle
            ? (classification.logicalResult.usedTiers
                      .map((tier) => tier.name)
                      .toList()
                    ..sort())
                  .join(',')
            : '-';
        final matches =
            classification is ClassifiedPuzzle &&
            classification.level == difficulty;
        if (!matches) {
          mismatchCount++;
        }

        stdout.writeln(
          'seed=$seed attempts=${result.attempts} '
          'nodes=${result.searchNodes} '
          'clues=${result.puzzle.clueCount} level=$level tiers=$tiers '
          'match=$matches '
          'genMs=${generationStopwatch.elapsedMilliseconds} '
          'classifyUs=${classificationStopwatch.elapsedMicroseconds} '
          'puzzle=${BoardCodec.encodeBoard(result.puzzle.puzzle)}',
        );
      } else if (result case GenerationFailure()) {
        failureCount++;
        stdout.writeln(
          'seed=$seed FAILED reason=${result.reason.name} '
          'attempts=${result.attempts} nodes=${result.searchNodes}',
        );
      }
    }

    stdout.writeln(
      'summary: $successCount/${seeds.length} succeeded, '
      'failures=$failureCount, mismatches=$mismatchCount, '
      'avgGenMs=${seeds.isEmpty ? 0 : totalGenerationMicroseconds ~/ seeds.length ~/ 1000}, '
      'avgClassifyUs=${successCount == 0 ? 0 : totalClassificationMicroseconds ~/ successCount}, '
      'avgAttempts=${successCount == 0 ? 0 : (totalAttempts / successCount).toStringAsFixed(1)}, '
      'avgNodes=${successCount == 0 ? 0 : totalSearchNodes ~/ successCount}, '
      'maxNodes=$maxSearchNodes',
    );

    if (failureCount > 0 || mismatchCount > 0 || successCount != seeds.length) {
      failed = true;
    }
  }

  if (failed) {
    exitCode = 1;
  }
}
