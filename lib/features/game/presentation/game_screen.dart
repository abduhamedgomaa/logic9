import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_motion.dart';
import '../../../application/game/game_controller.dart';
import '../../../application/game/game_state.dart';
import '../../../domain/sudoku/board.dart';
import '../../../domain/sudoku/board_geometry.dart';
import '../../../domain/sudoku/difficulty.dart';
import '../../../shared/sound/app_sounds.dart';
import '../../../shared/widgets/soft_backdrop.dart';
import 'game_celebration.dart';
import 'game_view_data.dart';
import 'widgets/game_actions.dart';
import 'widgets/game_feedback_line.dart';
import 'widgets/game_header.dart';
import 'widgets/game_info_bar.dart';
import 'widgets/game_overlays.dart';
import 'widgets/game_settings_sheet.dart';
import 'widgets/number_pad.dart';
import 'widgets/sudoku_board.dart';

/// Main play screen.
///
/// All gameplay decisions stay in [GameController]. This widget owns only
/// selection, the temporary hint glow, and the presentation-only unit flash.
/// The layout is fixed: it never scrolls, and every section is sized from the
/// real space reported by [LayoutBuilder].
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.controller,
    required this.onBack,
    required this.onStartNewGame,
    required this.onWinReady,
  });

  final GameController controller;
  final VoidCallback onBack;
  final ValueChanged<DifficultyLevel> onStartNewGame;
  final VoidCallback onWinReady;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  int? _selectedIndex;
  int? _hintedIndex;
  Timer? _hintTimer;
  Timer? _flashTimer;
  String? _sessionId;
  DifficultyLevel _difficulty = DifficultyLevel.easy;
  SudokuBoard? _lastBoard;
  Set<int> _flashCells = const <int>{};
  int _flashRevision = 0;
  bool _winHandled = false;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerState);
    final session = widget.controller.state.session;
    _sessionId = session?.id;
    _difficulty = session?.difficulty ?? DifficultyLevel.easy;
    _lastBoard = session?.board;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _revealed = true);
      }
    });
  }

  @override
  void didUpdateWidget(GameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerState);
      widget.controller.addListener(_handleControllerState);
      _hintTimer?.cancel();
      _flashTimer?.cancel();
      final session = widget.controller.state.session;
      _sessionId = session?.id;
      _difficulty = session?.difficulty ?? DifficultyLevel.easy;
      _lastBoard = session?.board;
      _selectedIndex = null;
      _hintedIndex = null;
      _flashCells = const <int>{};
      _flashRevision++;
      _winHandled = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerState);
    _hintTimer?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  void _handleControllerState(GameState state) {
    if (!mounted) {
      return;
    }

    final session = state.session;
    final board = session?.board;
    final flashes = session != null && board != null && _lastBoard != null
        ? detectNewlyCompletedUnits(
            previous: _lastBoard!,
            current: board,
            solution: session.solution,
          )
        : const <UnitFlash>[];
    final sessionChanged = session?.id != _sessionId;
    final difficultyChanged =
        session != null && session.difficulty != _difficulty;
    final sessionRemoved = session == null && _sessionId != null;

    _lastBoard = board;

    // Controller notifications also carry timer ticks, so rebuild every time
    // rather than only when the board or session identity changes.
    setState(() {
      if (sessionChanged || sessionRemoved) {
        _sessionId = session?.id;
        _selectedIndex = null;
        _resetHint();
        _flashCells = const <int>{};
        _flashRevision++;
        _winHandled = false;
      }
      if (difficultyChanged) {
        _difficulty = session.difficulty;
      }
      if (session == null) {
        _resetHint();
      }
      if (flashes.isNotEmpty) {
        _flashCells = flashes.expand((flash) => flash.cells).toSet();
        _flashRevision++;
      }
    });

    if (flashes.isNotEmpty) {
      final completedBox = flashes.any((flash) => flash.type == UnitType.box);
      if (completedBox) {
        AppSounds.instance.playBoxComplete();
      } else {
        AppSounds.instance.playComplete();
      }
      _startFlashTimer(finishWithWin: state.status == GameStatus.completed);
    } else if (state.status == GameStatus.completed && !_winHandled) {
      AppSounds.instance.playComplete();
      _scheduleWinReady();
    }
  }

  void _resetHint() {
    _hintTimer?.cancel();
    _hintTimer = null;
    _hintedIndex = null;
  }

  void _startFlashTimer({required bool finishWithWin}) {
    _flashTimer?.cancel();
    final duration = AppMotion.effective(context, AppMotion.flash);

    void finish() {
      if (!mounted) {
        return;
      }
      setState(() {
        _flashCells = const <int>{};
        _flashRevision++;
      });
      if (finishWithWin) {
        _notifyWinReady();
      }
    }

    if (duration == Duration.zero) {
      finish();
    } else {
      _flashTimer = Timer(duration, finish);
    }
  }

  void _scheduleWinReady() {
    _flashTimer?.cancel();
    final duration = AppMotion.effective(context, AppMotion.flash);
    if (duration == Duration.zero) {
      _notifyWinReady();
    } else {
      _flashTimer = Timer(duration, _notifyWinReady);
    }
  }

  void _notifyWinReady() {
    if (_winHandled) {
      return;
    }
    _winHandled = true;
    widget.onWinReady();
  }

  void _selectCell(int index) {
    if (widget.controller.state.status != GameStatus.ready) {
      return;
    }
    setState(() => _selectedIndex = index);
  }

  void _enterDigit(int digit) {
    final state = widget.controller.state;
    final index = _selectedIndex;
    if (state.status != GameStatus.ready || index == null) {
      return;
    }
    final session = state.session;
    if (session == null || session.board.isGivenAt(index)) {
      return;
    }
    widget.controller.enterDigit(index, digit);
  }

  void _clearSelected() {
    final index = _selectedIndex;
    if (index == null) {
      return;
    }
    widget.controller.clearCell(index);
  }

  void _useHint() {
    final hint = widget.controller.useHint();
    if (hint == null) {
      return;
    }

    _hintTimer?.cancel();
    setState(() => _hintedIndex = hint.cellIndex);
    _hintTimer = Timer(AppMotion.hintHighlight, () {
      if (mounted) {
        setState(() => _hintedIndex = null);
      }
    });
  }

  void _retryGeneration() {
    final error = widget.controller.state.lastGenerationError;
    if (error != null) {
      widget.onStartNewGame(error.difficulty);
    }
  }

  Future<void> _openSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return GameSettingsSheet(
          controller: widget.controller,
          initialDifficulty: _difficulty,
          onStartNewGame: widget.onStartNewGame,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final view = GameViewData(
      state: state,
      selectedIndex: _selectedIndex,
      hintedIndex: _hintedIndex,
      flashingCells: _flashCells,
    );
    final message = buildGameMessage(view: view);
    final reduceMotion = AppMotion.reduceMotion(context);
    final duration = AppMotion.effective(context, AppMotion.reveal);
    final curve = AppMotion.curveFor(context);
    final begin = reduceMotion ? Offset.zero : const Offset(0, 0.01);

    return Scaffold(
      body: Stack(
        children: <Widget>[
          const Positioned.fill(child: SoftBackdrop()),
          SafeArea(
            child: AnimatedSlide(
              offset: _revealed || reduceMotion ? Offset.zero : begin,
              duration: duration,
              curve: curve,
              child: AnimatedOpacity(
                opacity: _revealed || reduceMotion ? 1 : 0,
                duration: duration,
                curve: curve,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return _buildFixedLayout(constraints, state, view, message);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFixedLayout(
    BoxConstraints constraints,
    GameState state,
    GameViewData view,
    GameMessage message,
  ) {
    final width = constraints.maxWidth;
    final height = constraints.maxHeight;
    final compactHeight = height < 620;
    final landscape = width >= 600 && width > height;
    final horizontal = width < 360 ? 8.0 : (width < 600 ? 16.0 : 24.0);
    final vertical = compactHeight ? 4.0 : (height < 800 ? 10.0 : 16.0);
    final gap = compactHeight ? 5.0 : (height < 800 ? 8.0 : 12.0);
    final headerHeight = compactHeight ? 36.0 : 44.0;
    final infoHeight = compactHeight ? 42.0 : 50.0;
    final actionsHeight = compactHeight ? 40.0 : 48.0;
    final feedbackHeight = compactHeight ? 26.0 : 30.0;
    final padRowHeight = compactHeight ? 36.0 : (height < 800 ? 44.0 : 50.0);
    final padRows = width >= 520 ? 1 : 2;
    final padHeight =
        padRowHeight * padRows + (padRows - 1) * (compactHeight ? 5.0 : 8.0);

    final header = SizedBox(height: headerHeight, child: _buildHeader());
    final infoBar = SizedBox(
      height: infoHeight,
      child: _buildInfoBar(state, view),
    );
    final actions = SizedBox(
      height: actionsHeight,
      child: _buildActions(state, view, actionsHeight),
    );
    final feedback = SizedBox(
      height: feedbackHeight,
      child: GameFeedbackLine(
        state: state,
        message: message,
        onRetry: _retryGeneration,
      ),
    );

    if (landscape) {
      final controlWidth = width >= 760 ? 300.0 : 260.0;
      final reserved = vertical * 2 + headerHeight + infoHeight + gap * 2;
      final boardSize = math
          .min(width - horizontal * 2 - controlWidth - 20, height - reserved)
          .clamp(180.0, 520.0)
          .toDouble();

      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontal,
          vertical: vertical,
        ),
        child: Column(
          children: <Widget>[
            header,
            SizedBox(height: gap),
            infoBar,
            SizedBox(height: gap),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: boardSize,
                        height: boardSize,
                        child: RepaintBoundary(child: _buildBoard(state, view)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: controlWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _buildNumberPad(view, padRowHeight),
                        SizedBox(height: gap),
                        actions,
                        const SizedBox(height: 2),
                        feedback,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final reserved =
        vertical * 2 +
        headerHeight +
        infoHeight +
        padHeight +
        actionsHeight +
        feedbackHeight +
        gap * 4 +
        2;
    final boardSize = math
        .min(width - horizontal * 2, height - reserved)
        .clamp(160.0, 620.0)
        .toDouble();

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          header,
          SizedBox(height: gap),
          infoBar,
          SizedBox(height: gap),
          Center(
            child: SizedBox(
              width: boardSize,
              height: boardSize,
              child: RepaintBoundary(child: _buildBoard(state, view)),
            ),
          ),
          SizedBox(height: gap),
          _buildNumberPad(view, padRowHeight),
          SizedBox(height: gap),
          actions,
          const SizedBox(height: 2),
          feedback,
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return GameHeader(
      onBackPressed: widget.onBack,
      onSettingsPressed: _openSettings,
    );
  }

  Widget _buildInfoBar(GameState state, GameViewData view) {
    final session = state.session;
    return GameInfoBar(
      difficulty: session?.difficulty ?? _difficulty,
      elapsed: session?.elapsed ?? Duration.zero,
      hintsUsed: session?.hintsUsed ?? 0,
      canHint: view.canUseHint,
      onHint: _useHint,
    );
  }

  Widget _buildBoard(GameState state, GameViewData view) {
    return Stack(
      children: <Widget>[
        SudokuBoardView(
          view: view,
          onCellTap: state.status == GameStatus.ready ? _selectCell : null,
          flashRevision: _flashRevision,
        ),
        if (state.status == GameStatus.paused)
          Positioned.fill(
            child: PausedOverlay(onResume: widget.controller.resume),
          ),
      ],
    );
  }

  Widget _buildNumberPad(GameViewData view, double rowHeight) {
    return NumberPad(
      enabled: view.canEnterValue,
      onDigit: _enterDigit,
      rowHeight: rowHeight,
    );
  }

  Widget _buildActions(
    GameState state,
    GameViewData view,
    double actionsHeight,
  ) {
    return GameActions(
      canUndo: state.canUndo,
      canRedo: state.canRedo,
      canClear: view.canClear,
      onUndo: widget.controller.undo,
      onRedo: widget.controller.redo,
      onClear: _clearSelected,
      height: actionsHeight,
    );
  }
}
