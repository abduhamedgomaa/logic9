import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/app/app.dart';
import 'package:logic9/app/theme/app_motion.dart';
import 'package:logic9/application/game/game_state.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/features/game/presentation/game_screen.dart';

import '../helpers/game_fakes.dart';

void main() {
  testWidgets('waits on the start screen before generating anything', (
    tester,
  ) async {
    final service = FakePuzzleGenerationService();
    final timer = FakeGameTimer();

    await tester.pumpWidget(
      Logic9App(generationService: service, timer: timer),
    );

    expect(service.tasks, isEmpty);
    expect(find.byKey(const Key('start-game-button')), findsOneWidget);
    expect(find.byKey(const Key('difficulty-easy')), findsOneWidget);
    expect(find.byKey(const Key('board-directionality')), findsNothing);
    expect(timer.startCount, 0);

    await tester.tap(find.byKey(const Key('difficulty-expert')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('start-game-button')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(service.tasks, hasLength(1));
    expect(
      service.tasks.single.request.config.difficulty,
      DifficultyLevel.expert,
    );
    expect(find.byKey(const Key('loading-progress')), findsOneWidget);
    expect(find.byKey(const Key('cancel-generation-button')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'enters play once, never regenerates on rebuild, and can go back',
    (tester) async {
      final service = FakePuzzleGenerationService();
      final timer = FakeGameTimer();

      await tester.pumpWidget(
        Logic9App(generationService: service, timer: timer),
      );
      await tester.tap(find.byKey(const Key('start-game-button')));
      await tester.pump(const Duration(milliseconds: 300));
      service.tasks.single.succeed();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('board-directionality')), findsOneWidget);
      expect(find.byKey(const Key('start-game-button')), findsNothing);
      expect(timer.startCount, 1);
      expect(timer.resetCount, 1);
      expect(timer.isRunning, isTrue);

      final controller = tester
          .widget<GameScreen>(find.byType(GameScreen))
          .controller;

      await tester.pumpWidget(
        Logic9App(generationService: service, timer: timer),
      );
      await tester.pump();
      expect(service.tasks, hasLength(1));

      await tester.tap(find.byKey(const Key('back-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('start-game-button')), findsOneWidget);
      expect(find.byKey(const Key('board-directionality')), findsNothing);
      expect(controller.state.status, GameStatus.idle);
      expect(controller.state.session, isNull);
      expect(timer.isRunning, isFalse);

      // A timer tick after Back used to republish `ready` and reopen the game.
      timer.advance(const Duration(seconds: 5));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('start-game-button')), findsOneWidget);
      expect(find.byKey(const Key('board-directionality')), findsNothing);
      expect(timer.startCount, 1);
      expect(service.tasks, hasLength(1));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('backgrounding after Back never resurrects the session', (
    tester,
  ) async {
    final service = FakePuzzleGenerationService();
    final timer = FakeGameTimer();
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );

    await tester.pumpWidget(
      Logic9App(generationService: service, timer: timer),
    );
    await tester.tap(find.byKey(const Key('start-game-button')));
    await tester.pump(const Duration(milliseconds: 300));
    service.tasks.single.succeed();
    await tester.pump(const Duration(milliseconds: 300));

    final controller = tester
        .widget<GameScreen>(find.byType(GameScreen))
        .controller;
    await tester.tap(find.byKey(const Key('back-button')));
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    timer.advance(const Duration(seconds: 2));
    await tester.pump();

    expect(find.byKey(const Key('start-game-button')), findsOneWidget);
    expect(find.byKey(const Key('board-directionality')), findsNothing);
    expect(controller.state.status, GameStatus.idle);
    expect(controller.state.session, isNull);
    expect(timer.isRunning, isFalse);
    expect(service.tasks, hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('cancel appears only with a previous session and restores it', (
    tester,
  ) async {
    final service = FakePuzzleGenerationService();
    final timer = FakeGameTimer();

    await tester.pumpWidget(
      Logic9App(generationService: service, timer: timer),
    );
    await tester.tap(find.byKey(const Key('start-game-button')));
    await tester.pump(const Duration(milliseconds: 300));
    service.tasks.single.succeed();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('cell-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pad-4')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('settings-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-game-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-new-game')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('loading-progress')), findsOneWidget);
    expect(find.byKey(const Key('cancel-generation-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('cancel-generation-button')));
    await tester.pumpAndSettle();

    expect(service.tasks.last.cancelCalled, isTrue);
    expect(find.byKey(const Key('board-directionality')), findsOneWidget);
    expect(find.byKey(const Key('loading-progress')), findsNothing);

    final controller = tester
        .widget<GameScreen>(find.byType(GameScreen))
        .controller;
    expect(controller.state.status, GameStatus.ready);
    expect(controller.state.session!.board.valueAt(2), 4);
    expect(timer.isRunning, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('a failed first generation returns to start with a retry', (
    tester,
  ) async {
    final service = FakePuzzleGenerationService();
    final timer = FakeGameTimer();

    await tester.pumpWidget(
      Logic9App(generationService: service, timer: timer),
    );
    await tester.tap(find.byKey(const Key('difficulty-medium')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('start-game-button')));
    await tester.pump(const Duration(milliseconds: 300));

    service.tasks.single.fail(
      reason: PuzzleGenerationFailureReason.attemptsExhausted,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('start-game-button')), findsOneWidget);
    expect(find.byKey(const Key('retry-button')), findsOneWidget);
    expect(find.textContaining('تعذّر توليد لغز'), findsOneWidget);
    expect(find.byKey(const Key('loading-progress')), findsNothing);

    await tester.tap(find.byKey(const Key('retry-button')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(service.tasks, hasLength(2));
    expect(
      service.tasks.last.request.config.difficulty,
      DifficultyLevel.medium,
    );
    expect(find.byKey(const Key('loading-progress')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('pauses on background and stays paused after returning', (
    tester,
  ) async {
    final service = FakePuzzleGenerationService();
    final timer = FakeGameTimer();
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );

    await tester.pumpWidget(
      Logic9App(generationService: service, timer: timer),
    );
    await tester.tap(find.byKey(const Key('start-game-button')));
    await tester.pump(const Duration(milliseconds: 300));
    service.tasks.single.succeed();
    await tester.pump(const Duration(milliseconds: 300));
    expect(timer.isRunning, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(timer.isRunning, isTrue);
    expect(find.byKey(const Key('pause-overlay')), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(timer.isRunning, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(timer.isRunning, isFalse);
    expect(find.byKey(const Key('pause-overlay')), findsOneWidget);

    await tester.tap(find.byKey(const Key('resume-button')));
    await tester.pump();
    expect(timer.isRunning, isTrue);
    expect(find.byKey(const Key('pause-overlay')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('completion flashes before the win screen and keeps difficulty', (
    tester,
  ) async {
    final service = FakePuzzleGenerationService();
    final timer = FakeGameTimer();

    await tester.pumpWidget(
      Logic9App(generationService: service, timer: timer),
    );
    await tester.tap(find.byKey(const Key('difficulty-hard')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('start-game-button')));
    await tester.pump(const Duration(milliseconds: 300));
    service.tasks.single.succeed();
    await tester.pump(const Duration(milliseconds: 300));

    final controller = tester
        .widget<GameScreen>(find.byType(GameScreen))
        .controller;
    expect(controller.useHint(), isNotNull);
    await tester.pump();

    final session = controller.state.session!;
    final empties = <int>[
      for (var index = 0; index < 81; index++)
        if (!session.board.isGivenAt(index) && session.board.isEmptyAt(index))
          index,
    ];
    for (final index in empties.take(empties.length - 1)) {
      expect(
        controller.enterDigit(index, session.solution.valueAt(index)),
        isTrue,
      );
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final last = empties.last;
    final digit = session.solution.valueAt(last);
    await tester.tap(find.byKey(Key('cell-$last')));
    await tester.pump();
    await tester.tap(find.byKey(Key('pad-$digit')));
    await tester.pump();

    expect(controller.state.status, GameStatus.completed);
    expect(find.byKey(Key('flash-cell-$last')), findsOneWidget);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.byKey(const Key('win-title')), findsNothing);

    await tester.pump(AppMotion.flash - const Duration(milliseconds: 1));
    expect(find.byKey(const Key('win-title')), findsNothing);

    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('win-title')), findsOneWidget);
    expect(find.byKey(const Key('new-puzzle-button')), findsOneWidget);
    expect(find.byKey(const Key('choose-difficulty-button')), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
    expect(find.byKey(const Key('win-hints')), findsOneWidget);
    expect(find.byType(GameScreen), findsNothing);
    expect(timer.isRunning, isFalse);

    await tester.tap(find.byKey(const Key('new-puzzle-button')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(service.tasks, hasLength(2));
    expect(service.tasks.last.request.config.difficulty, DifficultyLevel.hard);
    expect(find.byKey(const Key('loading-progress')), findsOneWidget);

    service.tasks.last.succeed();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('board-directionality')), findsOneWidget);
    expect(controller.state.session!.difficulty, DifficultyLevel.hard);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('choosing difficulty from Win stays on Start', (tester) async {
    final service = FakePuzzleGenerationService();
    final timer = FakeGameTimer();

    await tester.pumpWidget(
      Logic9App(generationService: service, timer: timer),
    );
    await tester.tap(find.byKey(const Key('start-game-button')));
    await tester.pump(const Duration(milliseconds: 300));
    service.tasks.single.succeed();
    await tester.pump(const Duration(milliseconds: 300));

    final controller = tester
        .widget<GameScreen>(find.byType(GameScreen))
        .controller;
    final session = controller.state.session!;
    for (var index = 0; index < 81; index++) {
      if (!session.board.isGivenAt(index)) {
        controller.enterDigit(index, session.solution.valueAt(index));
      }
    }
    await tester.pump();
    await tester.pump(AppMotion.flash);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('win-title')), findsOneWidget);

    await tester.tap(find.byKey(const Key('choose-difficulty-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('start-game-button')), findsOneWidget);
    expect(find.byKey(const Key('board-directionality')), findsNothing);
    expect(controller.state.status, GameStatus.idle);
    expect(controller.state.session, isNull);
    expect(timer.isRunning, isFalse);

    timer.advance(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byKey(const Key('start-game-button')), findsOneWidget);
    expect(service.tasks, hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
