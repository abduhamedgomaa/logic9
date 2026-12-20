import 'dart:async';

import 'package:flutter/material.dart';

import '../application/game/game_controller.dart';
import '../application/game/game_state.dart';
import '../application/game/game_timer.dart';
import '../application/generation/puzzle_generation_service.dart';
import '../domain/sudoku/difficulty.dart';
import '../features/game/presentation/game_screen.dart';
import '../features/game/presentation/loading_screen.dart';
import '../features/game/presentation/win_screen.dart';
import '../features/start/presentation/start_screen.dart';
import '../infrastructure/generation/isolate_puzzle_generation_service.dart';
import 'transitions/soft_page_transitions.dart';

enum _GamePhase { start, loading, playing, won }

/// Owns the controller and the local presentation flow:
/// Start → Loading → Game → Win.
///
/// Generation is never started from [build] or from [initState]; every request
/// goes through [_beginGame]. Completion is published by the controller at once,
/// but the Win phase is entered only after [GameScreen] reports that the final
/// unit flash has finished.
class GameRoot extends StatefulWidget {
  const GameRoot({super.key, this.generationService, this.timer});

  final PuzzleGenerationService? generationService;
  final GameTimer? timer;

  @override
  State<GameRoot> createState() => _GameRootState();
}

class _GameRootState extends State<GameRoot> with WidgetsBindingObserver {
  late final GameController _controller;
  _GamePhase _phase = _GamePhase.start;
  DifficultyLevel _selectedDifficulty = DifficultyLevel.easy;
  GameGenerationError? _startError;

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      generationService:
          widget.generationService ?? IsolatePuzzleGenerationService(),
      timer: widget.timer,
    );
    _controller.addListener(_handleControllerState);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_handleControllerState);
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `inactive` is transient (for example during a system overlay). Only a
    // real background transition pauses the game. Returning to the app keeps
    // the session paused until the player presses Resume.
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _controller.pause();
      case AppLifecycleState.resumed:
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _setPhase(_GamePhase phase) {
    if (_phase == phase) {
      return;
    }
    setState(() => _phase = phase);
  }

  void _setStartError(GameGenerationError? error) {
    if (identical(_startError, error)) {
      return;
    }
    setState(() => _startError = error);
  }

  void _handleControllerState(GameState state) {
    if (!mounted) {
      return;
    }

    final session = state.session;
    // Going back to Start is an explicit user intent. A late notification from
    // an abandoned session must never pull GameScreen (or WinScreen) back in.
    final atStart = _phase == _GamePhase.start;
    switch (state.status) {
      case GameStatus.generating:
        _setPhase(_GamePhase.loading);
        _setStartError(null);
      case GameStatus.idle:
        _setPhase(_GamePhase.start);
        _setStartError(state.lastGenerationError);
      case GameStatus.ready:
        if (atStart) {
          break;
        }
        if (session != null) {
          if (_selectedDifficulty != session.difficulty) {
            setState(() => _selectedDifficulty = session.difficulty);
          }
          _setPhase(_GamePhase.playing);
        } else {
          _setPhase(_GamePhase.start);
          _setStartError(state.lastGenerationError);
        }
      case GameStatus.paused:
        if (atStart) {
          break;
        }
        if (session != null) {
          _setPhase(_GamePhase.playing);
        } else {
          _setPhase(_GamePhase.start);
          _setStartError(state.lastGenerationError);
        }
      case GameStatus.completed:
        if (atStart) {
          break;
        }
        if (session == null) {
          _setPhase(_GamePhase.start);
          _setStartError(state.lastGenerationError);
        } else if (_phase != _GamePhase.playing) {
          // A completion restored from another phase (for example by cancelling
          // a newer generation) does not need to wait for a fresh flash.
          _setPhase(_GamePhase.won);
        }
    }
  }

  void _beginGame(DifficultyLevel difficulty) {
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedDifficulty = difficulty;
      _startError = null;
      _phase = _GamePhase.loading;
    });
    _controller.startNewGame(difficulty);
  }

  void _retryFromStart() {
    _beginGame(_startError?.difficulty ?? _selectedDifficulty);
  }

  void _handleWinReady() {
    if (!mounted) {
      return;
    }
    final state = _controller.state;
    if (state.status == GameStatus.completed && state.session != null) {
      _setPhase(_GamePhase.won);
    }
  }

  void _backToStart() {
    if (!mounted) {
      return;
    }
    // End the session before changing the phase. The controller is the source
    // of truth: leaving its timer/history alive here is what used to make the
    // next tick re-enter GameScreen. This also covers the Win screen's
    // "choose difficulty" action.
    _controller.leaveSession();
    setState(() {
      _phase = _GamePhase.start;
      _startError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SoftPageSwitcher(pageKey: _phase.name, child: _buildCurrentPhase());
  }

  Widget _buildCurrentPhase() {
    switch (_phase) {
      case _GamePhase.start:
        return StartScreen(
          initialDifficulty: _selectedDifficulty,
          generationError: _startError,
          onStart: _beginGame,
          onRetry: _retryFromStart,
        );
      case _GamePhase.loading:
        return LoadingScreen(
          difficulty: _selectedDifficulty,
          canCancel: _controller.state.session != null,
          onCancel: _controller.cancelGeneration,
        );
      case _GamePhase.playing:
        return GameScreen(
          controller: _controller,
          onBack: _backToStart,
          onStartNewGame: _beginGame,
          onWinReady: _handleWinReady,
        );
      case _GamePhase.won:
        final session = _controller.state.session;
        return WinScreen(
          difficulty: session?.difficulty ?? _selectedDifficulty,
          elapsed: session?.elapsed ?? Duration.zero,
          hintsUsed: session?.hintsUsed ?? 0,
          onNewPuzzle: () => _beginGame(_selectedDifficulty),
          onChooseDifficulty: _backToStart,
        );
    }
  }
}
