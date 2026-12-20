import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/app/theme/app_colors.dart';
import 'package:logic9/app/theme/app_theme.dart';
import 'package:logic9/application/game/game_state.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/features/game/presentation/game_strings.dart';
import 'package:logic9/features/start/presentation/start_screen.dart';
import 'package:logic9/shared/widgets/soft_card.dart';
import 'package:logic9/shared/widgets/soft_pressable.dart';

Widget _host({
  required GameGenerationError? error,
  required void Function(DifficultyLevel) onStart,
  required VoidCallback onRetry,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        ),
      );
    },
    home: StartScreen(
      initialDifficulty: DifficultyLevel.easy,
      generationError: error,
      onStart: onStart,
      onRetry: onRetry,
    ),
  );
}

void main() {
  testWidgets('shows four levels and starts with the chosen one', (
    tester,
  ) async {
    final started = <DifficultyLevel>[];
    await tester.pumpWidget(
      _host(error: null, onStart: started.add, onRetry: () {}),
    );

    expect(find.text(GameStrings.appName), findsOneWidget);
    expect(find.text(GameStrings.startTagline), findsOneWidget);
    expect(find.text(GameStrings.challengeTitle), findsOneWidget);
    for (final copy in const <String>[
      GameStrings.easyDescription,
      GameStrings.mediumDescription,
      GameStrings.hardDescription,
      GameStrings.expertDescription,
    ]) {
      expect(find.text(copy), findsOneWidget, reason: 'Missing $copy');
    }
    const challenges = <DifficultyLevel, String>{
      DifficultyLevel.easy: GameStrings.easyChallenge,
      DifficultyLevel.medium: GameStrings.mediumChallenge,
      DifficultyLevel.hard: GameStrings.hardChallenge,
      DifficultyLevel.expert: GameStrings.expertChallenge,
    };
    for (final entry in challenges.entries) {
      final tile = tester.widget<SoftPressable>(
        find.byKey(Key('difficulty-${entry.key.name}')),
      );
      expect(tile.semanticLabel, entry.value);
    }
    for (final level in DifficultyLevel.values) {
      expect(find.byKey(Key('difficulty-${level.name}')), findsOneWidget);
    }
    expect(find.byType(SoftCard), findsNothing);

    await tester.tap(find.byKey(const Key('difficulty-expert')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('start-game-button')));

    expect(started, <DifficultyLevel>[DifficultyLevel.expert]);
  });

  testWidgets('shows a generation failure with a retry action', (tester) async {
    var retries = 0;
    const error = GameGenerationError(
      reason: PuzzleGenerationFailureReason.timedOut,
      difficulty: DifficultyLevel.medium,
      seed: 3,
    );
    await tester.pumpWidget(
      _host(error: error, onStart: (_) {}, onRetry: () => retries++),
    );

    expect(find.textContaining('وقتًا أطول'), findsOneWidget);
    await tester.tap(find.byKey(const Key('retry-button')));
    expect(retries, 1);
  });

  testWidgets('highlights the selected level inside the card', (tester) async {
    await tester.pumpWidget(
      _host(error: null, onStart: (_) {}, onRetry: () {}),
    );

    final easy = tester.widget<SoftPressable>(
      find.byKey(const Key('difficulty-easy')),
    );
    expect(easy.backgroundColor, AppColors.lavender);

    await tester.tap(find.byKey(const Key('difficulty-hard')));
    await tester.pump();

    final hard = tester.widget<SoftPressable>(
      find.byKey(const Key('difficulty-hard')),
    );
    final easyAfter = tester.widget<SoftPressable>(
      find.byKey(const Key('difficulty-easy')),
    );
    expect(hard.backgroundColor, AppColors.lavender);
    expect(easyAfter.backgroundColor, isNot(AppColors.lavender));
    expect(find.byKey(const Key('start-game-button')), findsOneWidget);
  });

  testWidgets('never scrolls, even in the compact layout', (tester) async {
    await tester.pumpWidget(
      _host(error: null, onStart: (_) {}, onRetry: () {}),
    );

    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(find.byType(ListView), findsNothing);
    expect(find.byType(GridView), findsNothing);
  });

  testWidgets('fits compact portrait and landscape with 1.5 text scale', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const error = GameGenerationError(
      reason: PuzzleGenerationFailureReason.timedOut,
      difficulty: DifficultyLevel.medium,
      seed: 3,
    );

    for (final size in const <Size>[Size(320, 568), Size(844, 390)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        _host(error: error, onStart: (_) {}, onRetry: () {}, textScale: 1.5),
      );
      await tester.pump();

      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow at $size with text scale 1.5',
      );
      expect(find.byKey(const Key('start-game-button')), findsOneWidget);
      expect(find.byKey(const Key('retry-button')), findsOneWidget);
      for (final level in DifficultyLevel.values) {
        expect(find.byKey(Key('difficulty-${level.name}')), findsOneWidget);
      }
    }
  });

  testWidgets('uses one corner motif instead of a repeated grid watermark', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(error: null, onStart: (_) {}, onRetry: () {}),
    );

    expect(find.byKey(const Key('start-corner-motif')), findsOneWidget);

    // The removed watermark filled the screen. Only the small corner detail
    // may have an explicit painter size.
    final sizedPainters = tester.widgetList<CustomPaint>(
      find.byType(CustomPaint),
    );
    final largePainters = sizedPainters.where((painter) {
      return painter.size.shortestSide > 120;
    }).toList();
    expect(largePainters, isEmpty);
  });
}
