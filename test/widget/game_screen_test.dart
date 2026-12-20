import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/app/theme/app_colors.dart';
import 'package:logic9/app/theme/app_motion.dart';
import 'package:logic9/app/theme/app_theme.dart';
import 'package:logic9/application/game/game_controller.dart';
import 'package:logic9/application/game/game_state.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';
import 'package:logic9/domain/sudoku/board.dart';
import 'package:logic9/domain/sudoku/difficulty.dart';
import 'package:logic9/features/game/presentation/game_screen.dart';
import 'package:logic9/features/game/presentation/game_strings.dart';
import 'package:logic9/shared/widgets/soft_pressable.dart';

import '../fixtures/sudoku_puzzles.dart';
import '../helpers/game_fakes.dart';

class _GameHost extends StatelessWidget {
  const _GameHost({
    required this.controller,
    this.textScale = 1,
    this.reduceMotion = false,
    this.onStartNewGame,
    this.onWinReady,
  });

  final GameController controller;
  final double textScale;
  final bool reduceMotion;
  final ValueChanged<DifficultyLevel>? onStartNewGame;
  final VoidCallback? onWinReady;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: reduceMotion,
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: GameScreen(
        controller: controller,
        onBack: () {},
        onStartNewGame:
            onStartNewGame ??
            (difficulty) => controller.startNewGame(difficulty),
        onWinReady: onWinReady ?? () {},
      ),
    );
  }
}

void main() {
  late FakePuzzleGenerationService service;
  late FakeGameTimer timer;
  late GameController controller;
  var sessionSerial = 0;

  setUp(() {
    service = FakePuzzleGenerationService();
    timer = FakeGameTimer();
    sessionSerial = 0;
    controller = GameController(
      generationService: service,
      timer: timer,
      seedSource: () => 7,
      sessionIdSource: () => 'session-${++sessionSerial}',
    );
    addTearDown(() async {
      await controller.dispose();
    });
  });

  Future<void> setSurface(
    WidgetTester tester, [
    Size size = const Size(390, 844),
  ]) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  Future<void> pumpScreen(
    WidgetTester tester, {
    double textScale = 1,
    bool reduceMotion = false,
    ValueChanged<DifficultyLevel>? onStartNewGame,
    VoidCallback? onWinReady,
  }) async {
    await tester.pumpWidget(
      _GameHost(
        controller: controller,
        textScale: textScale,
        reduceMotion: reduceMotion,
        onStartNewGame: onStartNewGame,
        onWinReady: onWinReady,
      ),
    );
    await tester.pump();
  }

  Future<void> startReadyGame(
    WidgetTester tester, {
    int seed = 1,
    SudokuBoard? puzzle,
    SudokuBoard? solution,
  }) async {
    controller.startNewGame(DifficultyLevel.easy, seed: seed);
    service.tasks.last.succeed(seed: seed, puzzle: puzzle, solution: solution);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  BoxDecoration cellDecoration(WidgetTester tester, int index) {
    final container = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(Key('cell-$index')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    return container.decoration! as BoxDecoration;
  }

  SoftPressable pressable(WidgetTester tester, String key) {
    return tester.widget<SoftPressable>(find.byKey(Key(key)));
  }

  testWidgets('renders the board LTR in the RTL shell with no Notes UI', (
    tester,
  ) async {
    await setSurface(tester);
    await pumpScreen(tester);
    await startReadyGame(tester);

    expect(find.text(GameStrings.appName), findsOneWidget);
    expect(find.text(GameStrings.gameName), findsOneWidget);
    expect(find.byKey(const Key('board-directionality')), findsOneWidget);

    final boardDirection = tester.widget<Directionality>(
      find.byKey(const Key('board-directionality')),
    );
    expect(boardDirection.textDirection, TextDirection.ltr);
    expect(
      Directionality.of(tester.element(find.byKey(const Key('cell-0')))),
      TextDirection.ltr,
    );
    expect(
      Directionality.of(tester.element(find.text(GameStrings.gameName))),
      TextDirection.rtl,
    );

    expect(find.text('سهل'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
    expect(find.byKey(const Key('pad-1')), findsOneWidget);
    expect(find.byKey(const Key('action-hint')), findsOneWidget);
    expect(find.byKey(const Key('action-notes')), findsNothing);
    expect(find.byKey(const Key('pad-clear')), findsNothing);
    expect(find.text('ملاحظات'), findsNothing);
    expect(find.byType(SingleChildScrollView), findsNothing);
  });

  testWidgets('selects an empty cell and enters a correct digit', (
    tester,
  ) async {
    await setSurface(tester);
    await pumpScreen(tester);
    await startReadyGame(tester);

    await tester.tap(find.byKey(const Key('cell-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(cellDecoration(tester, 2).color, AppColors.skyBlue);
    expect(find.text(GameStrings.chooseDigit), findsOneWidget);

    await tester.tap(find.byKey(const Key('pad-4')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(controller.state.session!.board.valueAt(2), 4);
    expect(controller.state.session!.mistakes, 0);
    expect(
      find.descendant(
        of: find.byKey(const Key('cell-2')),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('marks a wrong player value with the soft error colour', (
    tester,
  ) async {
    await setSurface(tester);
    await pumpScreen(tester);
    await startReadyGame(tester);

    await tester.tap(find.byKey(const Key('cell-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pad-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(controller.state.session!.mistakes, 1);
    expect(cellDecoration(tester, 2).color, AppColors.skyBlue);

    final wrongText = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('cell-2')),
        matching: find.text('1'),
      ),
    );
    expect(wrongText.style?.color, AppColors.error);
    expect(find.text(GameStrings.wrongDigit), findsOneWidget);

    await tester.tap(find.byKey(const Key('cell-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(cellDecoration(tester, 2).color, AppColors.errorTint);
  });

  testWidgets('disables the pad for givens and outside ready status', (
    tester,
  ) async {
    await setSurface(tester);
    await pumpScreen(tester);
    await startReadyGame(tester);

    await tester.tap(find.byKey(const Key('cell-0')));
    await tester.pump();
    expect(pressable(tester, 'pad-1').onTap, isNull);
    expect(pressable(tester, 'action-clear').onTap, isNull);

    expect(controller.pause(), isTrue);
    await tester.pump();
    expect(find.byKey(const Key('pause-overlay')), findsOneWidget);
    expect(pressable(tester, 'pad-1').onTap, isNull);
    expect(pressable(tester, 'action-hint').onTap, isNull);
    expect(timer.isRunning, isFalse);

    await tester.tap(find.byKey(const Key('resume-button')));
    await tester.pump();
    expect(find.byKey(const Key('pause-overlay')), findsNothing);
    expect(timer.isRunning, isTrue);

    await tester.tap(find.byKey(const Key('cell-2')));
    await tester.pump();
    expect(pressable(tester, 'pad-1').onTap, isNotNull);
    expect(pressable(tester, 'action-clear').onTap, isNull);
  });

  testWidgets('reveals a hint with a temporary glow and message', (
    tester,
  ) async {
    await setSurface(tester);
    await pumpScreen(tester);
    await startReadyGame(tester);

    await tester.tap(find.byKey(const Key('action-hint')));
    await tester.pump();

    final session = controller.state.session!;
    expect(session.hintsUsed, 1);
    final hintIndex = session.hintedCells.single;
    expect(find.text(GameStrings.hintApplied), findsOneWidget);
    expect(cellDecoration(tester, hintIndex).color, AppColors.hintTint);
    expect(find.byKey(Key('hint-cell-$hintIndex')), findsOneWidget);

    await tester.pump(AppMotion.hintHighlight);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(GameStrings.hintApplied), findsNothing);
    expect(cellDecoration(tester, hintIndex).color, isNot(AppColors.hintTint));
    expect(timer.isRunning, isTrue);
  });

  testWidgets('undo, redo, and clear mirror the controller history', (
    tester,
  ) async {
    await setSurface(tester);
    await pumpScreen(tester);
    await startReadyGame(tester);

    expect(pressable(tester, 'action-undo').onTap, isNull);
    expect(pressable(tester, 'action-redo').onTap, isNull);

    await tester.tap(find.byKey(const Key('cell-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pad-4')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(pressable(tester, 'action-undo').onTap, isNotNull);
    expect(pressable(tester, 'action-redo').onTap, isNull);
    expect(pressable(tester, 'action-clear').onTap, isNotNull);

    await tester.tap(find.byKey(const Key('action-undo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(controller.state.session!.board.valueAt(2), 0);
    expect(
      find.descendant(
        of: find.byKey(const Key('cell-2')),
        matching: find.text('4'),
      ),
      findsNothing,
    );
    expect(pressable(tester, 'action-redo').onTap, isNotNull);

    await tester.tap(find.byKey(const Key('action-redo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(controller.state.session!.board.valueAt(2), 4);
    await tester.tap(find.byKey(const Key('action-clear')));
    await tester.pump();
    expect(controller.state.session!.board.valueAt(2), 0);
  });

  testWidgets('settings route a confirmed new game through the callback', (
    tester,
  ) async {
    await setSurface(tester);
    final levels = <DifficultyLevel>[];
    await pumpScreen(
      tester,
      onStartNewGame: (level) {
        levels.add(level);
        controller.startNewGame(level);
      },
    );
    await startReadyGame(tester);

    await tester.tap(find.byKey(const Key('settings-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('difficulty-hard')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('new-game-button')));
    await tester.pumpAndSettle();

    expect(find.text(GameStrings.newGameConfirmTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-new-game')));
    await tester.pump();

    expect(levels, <DifficultyLevel>[DifficultyLevel.hard]);
    expect(service.tasks, hasLength(2));
    expect(service.tasks.last.request.config.difficulty, DifficultyLevel.hard);

    service.tasks.last.succeed();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(controller.state.session!.difficulty, DifficultyLevel.hard);
    expect(find.text('صعب'), findsOneWidget);
  });

  testWidgets('generation failure keeps an inline retry with the level', (
    tester,
  ) async {
    await setSurface(tester);
    final levels = <DifficultyLevel>[];
    await pumpScreen(
      tester,
      onStartNewGame: (level) {
        levels.add(level);
        controller.startNewGame(level);
      },
    );
    await startReadyGame(tester);

    await tester.tap(find.byKey(const Key('settings-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('difficulty-medium')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('new-game-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-new-game')));
    await tester.pump();

    service.tasks.last.fail(reason: PuzzleGenerationFailureReason.timedOut);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('retry-button')), findsOneWidget);
    expect(find.textContaining('وقتًا أطول'), findsOneWidget);
    expect(controller.state.status, GameStatus.ready);

    await tester.tap(find.byKey(const Key('retry-button')));
    await tester.pump();

    expect(levels.last, DifficultyLevel.medium);
    expect(service.tasks, hasLength(3));
    expect(
      service.tasks.last.request.config.difficulty,
      DifficultyLevel.medium,
    );

    service.tasks.last.succeed();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('retry-button')), findsNothing);
    expect(find.text('متوسط'), findsOneWidget);
  });

  testWidgets('final completion flashes before reporting win readiness', (
    tester,
  ) async {
    await setSurface(tester);
    var winCallbacks = 0;
    await pumpScreen(tester, onWinReady: () => winCallbacks++);
    await startReadyGame(tester);

    timer.advance(const Duration(seconds: 5));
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
    expect(winCallbacks, 0);

    final last = empties.last;
    final digit = session.solution.valueAt(last);
    await tester.tap(find.byKey(Key('cell-$last')));
    await tester.pump();
    await tester.tap(find.byKey(Key('pad-$digit')));
    await tester.pump();

    expect(controller.state.status, GameStatus.completed);
    expect(find.byKey(Key('flash-cell-$last')), findsOneWidget);
    expect(winCallbacks, 0);

    await tester.pump(AppMotion.flash - const Duration(milliseconds: 1));
    expect(find.byKey(Key('flash-cell-$last')), findsOneWidget);
    expect(winCallbacks, 0);

    await tester.pump(const Duration(milliseconds: 2));
    expect(winCallbacks, 1);
  });

  testWidgets('flashes multiple units completed by one move', (tester) async {
    await setSurface(tester);
    await pumpScreen(tester);

    final values = List<int>.of(classicSolutionBoard().values);
    values[0] = 0;
    final nearlyComplete = SudokuBoard.fromValues(
      values,
      givens: values.map((value) => value != 0),
    );
    await startReadyGame(tester, puzzle: nearlyComplete);

    final digit = classicSolutionBoard().valueAt(0);
    await tester.tap(find.byKey(const Key('cell-0')));
    await tester.pump();
    await tester.tap(find.byKey(Key('pad-$digit')));
    await tester.pump();

    expect(find.byKey(const Key('flash-cell-0')), findsOneWidget);
    expect(find.byKey(const Key('flash-cell-8')), findsOneWidget);
    expect(find.byKey(const Key('flash-cell-72')), findsOneWidget);
    expect(find.byKey(const Key('flash-cell-40')), findsNothing);
    expect(controller.state.status, GameStatus.completed);
  });

  testWidgets('rebuilding without a board change does not repeat a flash', (
    tester,
  ) async {
    await setSurface(tester);
    await pumpScreen(tester);

    final values = List<int>.of(classicSolutionBoard().values);
    values[0] = 0;
    final nearlyComplete = SudokuBoard.fromValues(
      values,
      givens: values.map((value) => value != 0),
    );
    await startReadyGame(tester, puzzle: nearlyComplete);

    await tester.tap(find.byKey(const Key('cell-0')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pad-5')));
    await tester.pump();
    expect(find.byKey(const Key('flash-cell-0')), findsOneWidget);

    await tester.pump(AppMotion.flash);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('flash-cell-0')), findsNothing);

    await tester.pumpWidget(
      _GameHost(controller: controller, onWinReady: () {}),
    );
    await tester.pump();
    expect(find.byKey(const Key('flash-cell-0')), findsNothing);
    expect(find.byKey(const Key('flash-cell-8')), findsNothing);
  });

  testWidgets('avoids overflow on small, landscape, and large screens', (
    tester,
  ) async {
    const sizes = <Size>[
      Size(320, 568),
      Size(390, 844),
      Size(844, 390),
      Size(800, 1280),
    ];
    const scales = <double>[1, 1.5];
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var game = 0;
    for (final size in sizes) {
      for (final scale in scales) {
        game += 1;
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          _GameHost(controller: controller, textScale: scale),
        );
        await tester.pump();
        controller.startNewGame(DifficultyLevel.easy, seed: game);
        service.tasks.last.succeed(seed: game);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow at $size with text scale $scale',
        );
        expect(find.byKey(const Key('board-directionality')), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsNothing);
        expect(find.byKey(const Key('start-game-button')), findsNothing);
      }
    }
  });

  testWidgets('reduce motion removes cell and button transitions', (
    tester,
  ) async {
    await setSurface(tester);
    await pumpScreen(tester, reduceMotion: true);
    await startReadyGame(tester);

    final cell = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(const Key('cell-2')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(cell.duration, Duration.zero);

    final padScale = tester.widget<AnimatedScale>(
      find.descendant(
        of: find.byKey(const Key('pad-1')),
        matching: find.byType(AnimatedScale),
      ),
    );
    expect(padScale.duration, Duration.zero);

    await tester.tap(find.byKey(const Key('cell-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pad-4')));
    await tester.pump();

    expect(controller.state.session!.board.valueAt(2), 4);
  });
}
