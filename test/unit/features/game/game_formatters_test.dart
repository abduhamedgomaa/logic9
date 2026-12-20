import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/application/game/game_state.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/features/game/presentation/game_formatters.dart';

void main() {
  group('formatElapsed', () {
    test('formats minutes and seconds with Latin digits', () {
      expect(formatElapsed(Duration.zero), '00:00');
      expect(formatElapsed(const Duration(seconds: 5)), '00:05');
      expect(formatElapsed(const Duration(minutes: 1, seconds: 5)), '01:05');
      expect(formatElapsed(const Duration(minutes: 59, seconds: 59)), '59:59');
    });

    test('adds an hours field after one hour', () {
      expect(formatElapsed(const Duration(hours: 1)), '1:00:00');
      expect(
        formatElapsed(const Duration(hours: 2, minutes: 3, seconds: 4)),
        '2:03:04',
      );
      expect(
        formatElapsed(const Duration(hours: 12, minutes: 34, seconds: 56)),
        '12:34:56',
      );
    });

    test('truncates sub-second values and clamps negatives', () {
      expect(formatElapsed(const Duration(milliseconds: 1999)), '00:01');
      expect(formatElapsed(const Duration(seconds: -5)), '00:00');
    });
  });

  group('difficultyLabel', () {
    test('returns Arabic labels for all levels', () {
      expect(difficultyLabel(DifficultyLevel.easy), 'سهل');
      expect(difficultyLabel(DifficultyLevel.medium), 'متوسط');
      expect(difficultyLabel(DifficultyLevel.hard), 'صعب');
      expect(difficultyLabel(DifficultyLevel.expert), 'خبير');
    });
  });

  group('generationErrorMessage', () {
    GameGenerationError error(PuzzleGenerationFailureReason reason) {
      return GameGenerationError(
        reason: reason,
        difficulty: DifficultyLevel.easy,
        seed: 1,
      );
    }

    test('returns a distinct Arabic message for every reason', () {
      final messages = <String>{};
      for (final reason in PuzzleGenerationFailureReason.values) {
        final message = generationErrorMessage(error(reason));
        expect(message, isNotEmpty);
        messages.add(message);
      }
      expect(messages, hasLength(PuzzleGenerationFailureReason.values.length));
    });

    test('uses friendly copy for representative failures', () {
      expect(
        generationErrorMessage(
          error(PuzzleGenerationFailureReason.attemptsExhausted),
        ),
        contains('تعذّر توليد لغز'),
      );
      expect(
        generationErrorMessage(error(PuzzleGenerationFailureReason.timedOut)),
        contains('وقتًا أطول'),
      );
      expect(
        generationErrorMessage(
          error(PuzzleGenerationFailureReason.invalidResponse),
        ),
        contains('غير صالح'),
      );
      expect(
        generationErrorMessage(
          error(PuzzleGenerationFailureReason.serviceDisposed),
        ),
        contains('غير متاحة'),
      );
    });

    test('never leaks internal diagnostics', () {
      const errorWithDiagnostics = GameGenerationError(
        reason: PuzzleGenerationFailureReason.workerError,
        difficulty: DifficultyLevel.hard,
        seed: 7,
        message: 'Isolate crashed at frame 42',
      );

      final message = generationErrorMessage(errorWithDiagnostics);
      expect(message, isNot(contains('Isolate')));
      expect(message, isNot(contains('42')));
    });
  });
}
