import '../../../application/game/game_state.dart';
import '../../../application/generation/puzzle_generation_service.dart';
import '../../../domain/sudoku/difficulty.dart';

/// Formats elapsed play time as `mm:ss`, or `h:mm:ss` after one hour.
///
/// Latin digits are used everywhere in the game UI, including Arabic copy.
String formatElapsed(Duration elapsed) {
  final totalSeconds = elapsed.isNegative ? 0 : elapsed.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;

  final minuteText = minutes.toString().padLeft(2, '0');
  final secondText = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$minuteText:$secondText';
  }
  return '$minuteText:$secondText';
}

/// Arabic label for a difficulty level.
String difficultyLabel(DifficultyLevel difficulty) {
  return switch (difficulty) {
    DifficultyLevel.easy => 'سهل',
    DifficultyLevel.medium => 'متوسط',
    DifficultyLevel.hard => 'صعب',
    DifficultyLevel.expert => 'خبير',
  };
}

/// A calm, user-facing Arabic explanation of a generation failure.
///
/// Internal diagnostics in [GameGenerationError.message] are intentionally not
/// shown; they stay available for logs and tests.
String generationErrorMessage(GameGenerationError error) {
  return switch (error.reason) {
    PuzzleGenerationFailureReason.attemptsExhausted =>
      'تعذّر توليد لغز مناسب في هذه المحاولة.',
    PuzzleGenerationFailureReason.timedOut =>
      'استغرق توليد اللغز وقتًا أطول من المتوقع.',
    PuzzleGenerationFailureReason.searchBudgetExhausted =>
      'تجاوز البحث حدّه المسموح قبل إيجاد لغز.',
    PuzzleGenerationFailureReason.watchdogTimeout =>
      'توقف مولّد اللغز دون استجابة.',
    PuzzleGenerationFailureReason.workerError =>
      'حدث خطأ غير متوقع أثناء توليد اللغز.',
    PuzzleGenerationFailureReason.workerExited =>
      'توقف مولّد اللغز بشكل غير متوقع.',
    PuzzleGenerationFailureReason.invalidResponse =>
      'أنتج المولّد لغزًا غير صالح.',
    PuzzleGenerationFailureReason.serviceDisposed =>
      'خدمة توليد الألغاز غير متاحة حاليًا.',
  };
}
