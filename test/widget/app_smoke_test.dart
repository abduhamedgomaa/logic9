import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/app/app.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/features/game/presentation/game_strings.dart';

import '../helpers/game_fakes.dart';

void main() {
  testWidgets('renders the start shell and generates only after Start', (
    tester,
  ) async {
    final service = FakePuzzleGenerationService();
    final timer = FakeGameTimer();

    await tester.pumpWidget(
      Logic9App(generationService: service, timer: timer),
    );

    expect(find.text(GameStrings.appName), findsOneWidget);
    expect(find.text(GameStrings.gameName), findsOneWidget);
    expect(find.byKey(const Key('start-game-button')), findsOneWidget);
    expect(service.tasks, isEmpty);

    await tester.tap(find.byKey(const Key('difficulty-easy')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('start-game-button')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(service.tasks, hasLength(1));
    expect(
      service.tasks.single.request.config.difficulty,
      DifficultyLevel.easy,
    );
    expect(find.byKey(const Key('loading-progress')), findsOneWidget);

    service.tasks.single.succeed();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('board-directionality')), findsOneWidget);
    expect(timer.isRunning, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
