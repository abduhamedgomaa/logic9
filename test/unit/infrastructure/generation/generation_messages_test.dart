import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/board_codec.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/domain/sudoku/generator.dart';
import 'package:logic9/infrastructure/generation/generation_messages.dart';

import '../../../fixtures/sudoku_puzzles.dart';

void main() {
  group('GenerationRequestDto', () {
    test('round-trips every generation config field', () {
      final request = PuzzleGenerationRequest(
        seed: 42,
        config: GenerationConfig(
          difficulty: DifficultyLevel.hard,
          maxAttempts: 7,
          timeLimit: const Duration(milliseconds: 1234),
          maxSearchSteps: 99,
          maxSearchNodes: 123456,
        ),
        watchdogTimeout: const Duration(seconds: 9),
      );

      final dto = GenerationRequestDto.fromRequest(request);
      final config = dto.toConfig();

      expect(dto.seed, 42);
      expect(config.difficulty, DifficultyLevel.hard);
      expect(config.maxAttempts, 7);
      expect(config.timeLimit, const Duration(milliseconds: 1234));
      expect(config.maxSearchSteps, 99);
      expect(config.maxSearchNodes, 123456);
    });

    test('keeps maxSearchNodes unset when the request leaves it null', () {
      final request = PuzzleGenerationRequest(
        seed: 1,
        config: GenerationConfig(difficulty: DifficultyLevel.easy),
      );

      final config = GenerationRequestDto.fromRequest(request).toConfig();

      expect(config.maxSearchNodes, isNull);
    });
  });

  group('GeneratedPuzzleDto', () {
    test('round-trips a valid puzzle and solution', () {
      final original = GeneratedPuzzle(
        puzzle: classicPuzzleBoard(),
        solution: classicSolutionBoard(),
        difficulty: DifficultyLevel.easy,
        seed: 7,
        generatorVersion: 1,
        classifierVersion: 1,
      );

      final restored = GeneratedPuzzleDto.fromDomain(original).toDomain();

      expect(
        BoardCodec.encodeBoard(restored.puzzle),
        BoardCodec.encodeBoard(classicPuzzleBoard()),
      );
      expect(
        BoardCodec.encodeBoard(restored.solution),
        BoardCodec.encodeBoard(classicSolutionBoard()),
      );
      expect(restored.difficulty, DifficultyLevel.easy);
      expect(restored.seed, 7);
      expect(restored.generatorVersion, 1);
      expect(restored.classifierVersion, 1);
    });

    test('rejects a malformed puzzle string', () {
      const dto = GeneratedPuzzleDto(
        puzzle: 'too-short',
        solution: classicSolution,
        difficulty: 'easy',
        seed: 1,
        generatorVersion: 1,
        classifierVersion: 1,
      );

      expect(dto.toDomain, throwsFormatException);
    });

    test('rejects a solution that contradicts a given', () {
      final sparsePuzzle = '1${List<String>.filled(80, '.').join()}';
      final dto = GeneratedPuzzleDto(
        puzzle: sparsePuzzle,
        solution: classicSolution,
        difficulty: 'easy',
        seed: 1,
        generatorVersion: 1,
        classifierVersion: 1,
      );

      expect(dto.toDomain, throwsFormatException);
    });

    test('rejects an unknown difficulty name', () {
      const dto = GeneratedPuzzleDto(
        puzzle: classicPuzzle,
        solution: classicSolution,
        difficulty: 'impossible',
        seed: 1,
        generatorVersion: 1,
        classifierVersion: 1,
      );

      expect(dto.toDomain, throwsArgumentError);
    });
  });
}
