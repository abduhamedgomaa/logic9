import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/app/theme/app_theme.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/features/game/presentation/game_strings.dart';
import 'package:logic9/features/game/presentation/win_screen.dart';

Widget _host({
  required VoidCallback onNewPuzzle,
  required VoidCallback onChooseDifficulty,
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
    home: WinScreen(
      difficulty: DifficultyLevel.easy,
      elapsed: const Duration(seconds: 65),
      hintsUsed: 2,
      onNewPuzzle: onNewPuzzle,
      onChooseDifficulty: onChooseDifficulty,
    ),
  );
}

void main() {
  testWidgets('shows time and hints with both next-step buttons', (
    tester,
  ) async {
    var newPuzzles = 0;
    var choices = 0;
    await tester.pumpWidget(
      _host(
        onNewPuzzle: () => newPuzzles++,
        onChooseDifficulty: () => choices++,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('win-title')), findsOneWidget);
    expect(find.text(GameStrings.winTitle), findsOneWidget);
    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new-puzzle-button')));
    expect(newPuzzles, 1);

    await tester.tap(find.byKey(const Key('choose-difficulty-button')));
    expect(choices, 1);
  });

  testWidgets('fits compact portrait and landscape with 1.5 text scale', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final size in const <Size>[Size(320, 568), Size(844, 390)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        _host(onNewPuzzle: () {}, onChooseDifficulty: () {}, textScale: 1.5),
      );
      await tester.pump();

      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow at $size with text scale 1.5',
      );
      expect(find.byKey(const Key('win-title')), findsOneWidget);
      expect(find.byKey(const Key('new-puzzle-button')), findsOneWidget);
      expect(find.byKey(const Key('choose-difficulty-button')), findsOneWidget);
    }
  });
}
