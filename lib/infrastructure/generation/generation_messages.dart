import 'dart:isolate';

import '../../application/generation/puzzle_generation_service.dart';
import '../../domain/sudoku/board.dart';
import '../../domain/sudoku/board_codec.dart';
import '../../domain/sudoku/difficulty.dart';
import '../../domain/sudoku/generator.dart';
import '../../domain/sudoku/validator.dart';

/// Message used to start one worker isolate.
///
/// Only primitive fields and the reply port cross the isolate boundary.
final class GenerationSpawnMessage {
  const GenerationSpawnMessage({
    required this.replyPort,
    required this.request,
  });

  final SendPort replyPort;
  final GenerationRequestDto request;
}

final class GenerationRequestDto {
  const GenerationRequestDto({
    required this.seed,
    required this.difficulty,
    required this.maxAttempts,
    required this.timeLimitMicroseconds,
    required this.maxSearchSteps,
    required this.maxSearchNodes,
  });

  factory GenerationRequestDto.fromRequest(PuzzleGenerationRequest request) {
    final config = request.config;
    return GenerationRequestDto(
      seed: request.seed,
      difficulty: config.difficulty.name,
      maxAttempts: config.maxAttempts,
      timeLimitMicroseconds: config.timeLimit.inMicroseconds,
      maxSearchSteps: config.maxSearchSteps,
      maxSearchNodes: config.maxSearchNodes,
    );
  }

  final int seed;
  final String difficulty;
  final int maxAttempts;
  final int timeLimitMicroseconds;
  final int maxSearchSteps;
  final int? maxSearchNodes;

  GenerationConfig toConfig() {
    return GenerationConfig(
      difficulty: DifficultyLevel.values.byName(difficulty),
      maxAttempts: maxAttempts,
      timeLimit: Duration(microseconds: timeLimitMicroseconds),
      maxSearchSteps: maxSearchSteps,
      maxSearchNodes: maxSearchNodes,
    );
  }
}

sealed class GenerationResponseDto {
  const GenerationResponseDto();
}

final class GenerationSuccessDto extends GenerationResponseDto {
  const GenerationSuccessDto({
    required this.puzzle,
    required this.attempts,
    required this.elapsedMicroseconds,
    required this.searchNodes,
  });

  factory GenerationSuccessDto.fromDomain(GenerationSuccess result) {
    return GenerationSuccessDto(
      puzzle: GeneratedPuzzleDto.fromDomain(result.puzzle),
      attempts: result.attempts,
      elapsedMicroseconds: result.elapsed.inMicroseconds,
      searchNodes: result.searchNodes,
    );
  }

  final GeneratedPuzzleDto puzzle;
  final int attempts;
  final int elapsedMicroseconds;
  final int searchNodes;
}

final class GenerationFailureDto extends GenerationResponseDto {
  const GenerationFailureDto({
    required this.reason,
    required this.requestedDifficulty,
    required this.seed,
    required this.attempts,
    required this.elapsedMicroseconds,
    required this.searchNodes,
  });

  factory GenerationFailureDto.fromDomain(GenerationFailure result) {
    return GenerationFailureDto(
      reason: result.reason.name,
      requestedDifficulty: result.requestedDifficulty.name,
      seed: result.seed,
      attempts: result.attempts,
      elapsedMicroseconds: result.elapsed.inMicroseconds,
      searchNodes: result.searchNodes,
    );
  }

  final String reason;
  final String requestedDifficulty;
  final int seed;
  final int attempts;
  final int elapsedMicroseconds;
  final int searchNodes;
}

final class GenerationErrorDto extends GenerationResponseDto {
  const GenerationErrorDto({required this.error, this.stackTrace});

  final String error;
  final String? stackTrace;
}

/// Sendable form of one generated puzzle.
final class GeneratedPuzzleDto {
  const GeneratedPuzzleDto({
    required this.puzzle,
    required this.solution,
    required this.difficulty,
    required this.seed,
    required this.generatorVersion,
    required this.classifierVersion,
  });

  factory GeneratedPuzzleDto.fromDomain(GeneratedPuzzle puzzle) {
    return GeneratedPuzzleDto(
      puzzle: BoardCodec.encodeBoard(puzzle.puzzle),
      solution: BoardCodec.encodeBoard(puzzle.solution),
      difficulty: puzzle.difficulty.name,
      seed: puzzle.seed,
      generatorVersion: puzzle.generatorVersion,
      classifierVersion: puzzle.classifierVersion,
    );
  }

  final String puzzle;
  final String solution;
  final String difficulty;
  final int seed;
  final int generatorVersion;
  final int classifierVersion;

  GeneratedPuzzle toDomain() {
    final level = DifficultyLevel.values.byName(difficulty);
    final puzzleBoard = BoardCodec.decodePuzzle(puzzle);
    final solutionBoard = SudokuBoard.fromValues(BoardCodec.decode(solution));
    const validator = SudokuValidator();

    if (!validator.validate(puzzleBoard).isValid) {
      throw const FormatException('The worker returned an invalid puzzle.');
    }
    if (!validator.validate(solutionBoard).isSolved) {
      throw const FormatException(
        'The worker returned an invalid or incomplete solution.',
      );
    }

    for (var index = 0; index < puzzleBoard.values.length; index++) {
      final given = puzzleBoard.valueAt(index);
      if (given != 0 && given != solutionBoard.valueAt(index)) {
        throw FormatException(
          'The worker returned a solution that contradicts given $index.',
        );
      }
    }

    return GeneratedPuzzle(
      puzzle: puzzleBoard,
      solution: solutionBoard,
      difficulty: level,
      seed: seed,
      generatorVersion: generatorVersion,
      classifierVersion: classifierVersion,
    );
  }
}
