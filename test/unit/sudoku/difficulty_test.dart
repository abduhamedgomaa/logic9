import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';

void main() {
  group('DifficultyLevel clue contract', () {
    test('defines every level in ascending difficulty order', () {
      expect(DifficultyLevel.values, const [
        DifficultyLevel.easy,
        DifficultyLevel.medium,
        DifficultyLevel.hard,
        DifficultyLevel.expert,
      ]);
    });

    test('uses the documented preferred clue counts', () {
      expect(DifficultyLevel.easy.preferredClueCount, 40);
      expect(DifficultyLevel.medium.preferredClueCount, 32);
      expect(DifficultyLevel.hard.preferredClueCount, 27);
      expect(DifficultyLevel.expert.preferredClueCount, 24);
    });

    test('uses the documented clue ranges', () {
      expect(DifficultyLevel.easy.minClueCount, 36);
      expect(DifficultyLevel.easy.maxClueCount, 45);

      expect(DifficultyLevel.medium.minClueCount, 30);
      expect(DifficultyLevel.medium.maxClueCount, 35);

      expect(DifficultyLevel.hard.minClueCount, 26);
      expect(DifficultyLevel.hard.maxClueCount, 29);

      expect(DifficultyLevel.expert.minClueCount, 22);
      expect(DifficultyLevel.expert.maxClueCount, 25);
    });

    test('keeps every preferred count inside its allowed range', () {
      for (final level in DifficultyLevel.values) {
        expect(
          level.allowsClueCount(level.preferredClueCount),
          isTrue,
          reason: '${level.name} preferred count must be allowed.',
        );
      }
    });

    test('accepts only the inclusive clue boundaries', () {
      for (final level in DifficultyLevel.values) {
        expect(
          level.allowsClueCount(level.minClueCount - 1),
          isFalse,
          reason: '${level.name} must reject a count below its minimum.',
        );
        expect(
          level.allowsClueCount(level.minClueCount),
          isTrue,
          reason: '${level.name} must accept its minimum.',
        );
        expect(
          level.allowsClueCount(level.maxClueCount),
          isTrue,
          reason: '${level.name} must accept its maximum.',
        );
        expect(
          level.allowsClueCount(level.maxClueCount + 1),
          isFalse,
          reason: '${level.name} must reject a count above its maximum.',
        );
      }
    });

    test('partitions clue counts from 22 through 45 without overlap', () {
      for (var clueCount = 22; clueCount <= 45; clueCount++) {
        final matchingLevels = [
          for (final level in DifficultyLevel.values)
            if (level.allowsClueCount(clueCount)) level,
        ];

        expect(
          matchingLevels,
          hasLength(1),
          reason: 'Clue count $clueCount must belong to exactly one level.',
        );
      }

      for (final level in DifficultyLevel.values) {
        expect(level.allowsClueCount(21), isFalse);
        expect(level.allowsClueCount(46), isFalse);
      }
    });

    test('keeps the ranges adjacent in descending difficulty order', () {
      expect(
        DifficultyLevel.expert.maxClueCount + 1,
        DifficultyLevel.hard.minClueCount,
      );
      expect(
        DifficultyLevel.hard.maxClueCount + 1,
        DifficultyLevel.medium.minClueCount,
      );
      expect(
        DifficultyLevel.medium.maxClueCount + 1,
        DifficultyLevel.easy.minClueCount,
      );
    });
  });
}
