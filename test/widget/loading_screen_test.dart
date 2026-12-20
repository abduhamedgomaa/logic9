import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/app/theme/app_theme.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/features/game/presentation/game_strings.dart';
import 'package:logic9/features/game/presentation/loading_screen.dart';

Widget _host({
  required bool canCancel,
  required VoidCallback onCancel,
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
    home: LoadingScreen(
      difficulty: DifficultyLevel.hard,
      canCancel: canCancel,
      onCancel: onCancel,
    ),
  );
}

void main() {
  testWidgets('shows progress without cancel on a first game', (tester) async {
    await tester.pumpWidget(_host(canCancel: false, onCancel: () {}));

    expect(find.byKey(const Key('loading-progress')), findsOneWidget);
    expect(find.text(GameStrings.generating), findsOneWidget);
    expect(find.text('صعب'), findsOneWidget);
    expect(find.byKey(const Key('cancel-generation-button')), findsNothing);
  });

  testWidgets('offers cancel when a previous session can be restored', (
    tester,
  ) async {
    var cancels = 0;
    await tester.pumpWidget(_host(canCancel: true, onCancel: () => cancels++));

    expect(find.byKey(const Key('cancel-generation-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('cancel-generation-button')));
    expect(cancels, 1);
  });

  testWidgets('fits a compact screen with 1.5 text scale', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _host(canCancel: true, onCancel: () {}, textScale: 1.5),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('loading-progress')), findsOneWidget);
    expect(find.byKey(const Key('cancel-generation-button')), findsOneWidget);
  });
}
