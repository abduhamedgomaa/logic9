import 'dart:async';
import 'dart:math';

import '../../domain/sudoku/board.dart';
import '../../domain/sudoku/board_geometry.dart';
import '../../domain/sudoku/candidates.dart';
import '../../domain/sudoku/difficulty.dart';
import '../../domain/sudoku/digit_mask.dart';
import '../../domain/sudoku/generator.dart';
import '../../domain/sudoku/techniques.dart';
import '../../domain/sudoku/validator.dart';
import '../generation/puzzle_generation_service.dart';
import 'game_state.dart';
import 'game_timer.dart';

typedef GameStateListener = void Function(GameState state);

/// Receives an exception thrown by a [GameStateListener].
///
/// Listener failures never interrupt a controller transition. When the
/// controller has no handler, errors are forwarded to
/// [Zone.current.handleUncaughtError].
typedef GameListenerErrorHandler =
    void Function(Object error, StackTrace stackTrace);

/// A hint that was applied to the board.
final class GameHint {
  const GameHint({
    required this.cellIndex,
    required this.digit,
    this.technique,
  });

  final int cellIndex;
  final int digit;

  /// The Tier 1 technique that made this cell a forced placement, when one
  /// exists. Null means the hint fell back to revealing the first empty cell.
  final SolvingTechnique? technique;

  @override
  String toString() => 'GameHint($cellIndex, $digit)';
}

/// Owns all gameplay rules and session lifecycle.
///
/// The controller knows only the application-level generation interface. It
/// has no dependency on isolates, transport DTOs, storage, or Flutter.
///
/// State listeners are notified synchronously. A listener that throws cannot
/// abort a transition or prevent later listeners from being notified: the
/// exception is reported through [listenerErrorHandler], or through
/// [Zone.current.handleUncaughtError] when no handler is supplied. The
/// controller still starts or stops its timer and keeps its internal state
/// consistent with the published [GameState].
final class GameController {
  GameController({
    required PuzzleGenerationService generationService,
    GameTimer? timer,
    int Function()? seedSource,
    String Function()? sessionIdSource,
    GameListenerErrorHandler? listenerErrorHandler,
  }) : this._(
         generationService,
         timer ?? StopwatchGameTimer(),
         seedSource ?? _randomSeed,
         sessionIdSource ?? _newSessionId,
         listenerErrorHandler,
       );

  GameController._(
    this._generationService,
    this._timer,
    this._seedSource,
    this._sessionIdSource,
    this._listenerErrorHandler,
  );

  /// Maximum number of board states kept for undo/redo, including the current
  /// state. History is never persisted.
  static const int historyLimit = 200;

  static const SudokuValidator _validator = SudokuValidator();
  static const CandidateCalculator _candidateCalculator = CandidateCalculator();

  final PuzzleGenerationService _generationService;
  final GameTimer _timer;
  final int Function() _seedSource;
  final String Function() _sessionIdSource;
  final GameListenerErrorHandler? _listenerErrorHandler;

  final Set<GameStateListener> _listeners = <GameStateListener>{};
  final List<_GameSnapshot> _history = <_GameSnapshot>[];
  int _historyCursor = -1;

  GameState _state = GameState.idle();
  int _requestId = 0;
  PuzzleGenerationTask? _task;
  _GenerationBackup? _backup;
  bool _disposed = false;

  GameState get state => _state;

  bool get isDisposed => _disposed;

  void addListener(GameStateListener listener) {
    _ensureNotDisposed();
    _listeners.add(listener);
  }

  void removeListener(GameStateListener listener) {
    _listeners.remove(listener);
  }

  // ---------------------------------------------------------------------------
  // Generation lifecycle
  // ---------------------------------------------------------------------------

  /// Starts a new puzzle and keeps the previous session untouched until the
  /// new puzzle succeeds and validates.
  ///
  /// Calling this while another generation is running cancels the earlier
  /// request. Only the latest [requestId] may mutate the state.
  void startNewGame(DifficultyLevel difficulty, {int? seed}) {
    _ensureNotDisposed();

    final request = PuzzleGenerationRequest(
      seed: seed ?? _seedSource(),
      config: GenerationConfig(difficulty: difficulty),
    );

    final requestId = ++_requestId;
    final previousTask = _task;
    _task = null;
    previousTask?.cancel();

    _backup ??= _captureBackup();

    _publish(
      _buildState(
        status: GameStatus.generating,
        session: _backup!.session,
        lastGenerationError: null,
      ),
    );

    // Publication runs listeners synchronously. A listener may cancel this
    // request, start a newer one, or dispose the controller. Never start a
    // superseded request after that, and never replace the newer task.
    if (_disposed || requestId != _requestId) {
      return;
    }

    try {
      final task = _generationService.start(request);
      if (_disposed || requestId != _requestId) {
        task.cancel();
        return;
      }
      _task = task;
      unawaited(
        task.result.then(
          (PuzzleGenerationOutcome outcome) {
            _onGenerationOutcome(requestId, request, outcome);
          },
          onError: (Object error, StackTrace stackTrace) {
            _onGenerationError(requestId, request, error, stackTrace);
          },
        ),
      );
    } catch (error, stackTrace) {
      _onGenerationError(requestId, request, error, stackTrace);
    }
  }

  /// Cancels an in-flight generation and restores the previous state.
  void cancelGeneration() {
    _ensureNotDisposed();
    if (_state.status != GameStatus.generating) {
      return;
    }

    _requestId += 1;
    final task = _task;
    _task = null;
    task?.cancel();
    _restorePreviousState();
  }

  /// Ends the current session and returns the controller to [GameStatus.idle].
  ///
  /// Leaving a game to the start screen must not leave a live timer or a
  /// pending generation behind: either could publish a new state and resurrect
  /// the abandoned session. This transition invalidates in-flight work, stops
  /// the clock, clears the history, then publishes the authoritative idle
  /// state. Unlike [cancelGeneration], nothing is restored.
  void leaveSession() {
    _ensureNotDisposed();

    _requestId += 1;
    final task = _task;
    _task = null;
    task?.cancel();
    _backup = null;

    _timer.reset();
    _history.clear();
    _historyCursor = -1;

    _publish(
      _buildState(
        status: GameStatus.idle,
        session: null,
        lastGenerationError: null,
      ),
    );
  }

  _GenerationBackup _captureBackup() {
    final previousStatus = _state.status == GameStatus.generating
        ? GameStatus.idle
        : _state.status;
    final previousSession = _state.session;
    final stoppedElapsed = _timer.stop();
    final elapsed = previousStatus == GameStatus.ready
        ? stoppedElapsed
        : previousSession?.elapsed ?? stoppedElapsed;

    return _GenerationBackup(
      status: previousStatus,
      session: previousSession,
      elapsed: elapsed,
      resumeTimer:
          previousStatus == GameStatus.ready && previousSession != null,
    );
  }

  void _onGenerationOutcome(
    int requestId,
    PuzzleGenerationRequest request,
    PuzzleGenerationOutcome outcome,
  ) {
    if (_disposed || requestId != _requestId) {
      return;
    }

    switch (outcome) {
      case PuzzleGenerationSucceeded():
        final generated = outcome.puzzle;
        final issue = _validateGenerated(request, generated);
        if (issue != null) {
          _failCurrentGeneration(
            reason: PuzzleGenerationFailureReason.invalidResponse,
            request: request,
            message: issue,
          );
          return;
        }
        _acceptGeneratedPuzzle(request, generated);
      case PuzzleGenerationFailed():
        _failCurrentGeneration(
          reason: outcome.reason,
          request: request,
          message: outcome.message,
          difficulty: outcome.requestedDifficulty,
          seed: outcome.seed,
        );
      case PuzzleGenerationCanceled():
        _restorePreviousState();
    }
  }

  void _onGenerationError(
    int requestId,
    PuzzleGenerationRequest request,
    Object error,
    StackTrace stackTrace,
  ) {
    if (_disposed || requestId != _requestId) {
      return;
    }

    _failCurrentGeneration(
      reason: PuzzleGenerationFailureReason.workerError,
      request: request,
      message: 'Failed to start puzzle generation: $error',
    );
  }

  String? _validateGenerated(
    PuzzleGenerationRequest request,
    GeneratedPuzzle generated,
  ) {
    if (generated.seed != request.seed) {
      return 'The generated puzzle has a different seed.';
    }
    if (generated.difficulty != request.config.difficulty) {
      return 'The generated puzzle has a different difficulty.';
    }

    final puzzle = generated.puzzle;
    final solution = generated.solution;
    if (!solution.isComplete) {
      return 'The generated solution is incomplete.';
    }
    if (!_validator.validate(solution).isSolved) {
      return 'The generated solution is invalid.';
    }
    if (!_validator.validate(puzzle).isValid) {
      return 'The generated puzzle contains conflicts.';
    }
    if (puzzle.isComplete) {
      return 'The generated puzzle has no empty cells.';
    }

    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      final value = puzzle.valueAt(index);
      if (!puzzle.isGivenAt(index) && value != 0) {
        return 'The generated puzzle contains a non-given entry.';
      }
      if (value != 0 && value != solution.valueAt(index)) {
        return 'A generated given contradicts the solution.';
      }
    }

    return null;
  }

  void _acceptGeneratedPuzzle(
    PuzzleGenerationRequest request,
    GeneratedPuzzle generated,
  ) {
    late final GameSession session;
    try {
      session = GameSession(
        id: _sessionIdSource(),
        board: SudokuBoard.fromPuzzle(generated.puzzle.values),
        solution: generated.solution,
        difficulty: generated.difficulty,
        seed: generated.seed,
        generatorVersion: generated.generatorVersion,
        classifierVersion: generated.classifierVersion,
      );
    } catch (error) {
      _failCurrentGeneration(
        reason: PuzzleGenerationFailureReason.invalidResponse,
        request: request,
        message: 'The generated session is invalid: $error',
      );
      return;
    }

    _backup = null;
    _task = null;
    _resetHistory(session);
    _timer.reset();
    _publish(
      _buildState(
        status: GameStatus.ready,
        session: session,
        lastGenerationError: null,
      ),
    );
    if (!_disposed && _state.status == GameStatus.ready) {
      _timer.start(Duration.zero, _onTimerTick);
    }
  }

  void _failCurrentGeneration({
    required PuzzleGenerationFailureReason reason,
    required PuzzleGenerationRequest request,
    String? message,
    DifficultyLevel? difficulty,
    int? seed,
  }) {
    _restorePreviousState(
      error: GameGenerationError(
        reason: reason,
        difficulty: difficulty ?? request.config.difficulty,
        seed: seed ?? request.seed,
        message: message,
      ),
    );
  }

  void _restorePreviousState({GameGenerationError? error}) {
    final backup = _backup;
    _backup = null;
    _task = null;

    if (backup == null) {
      _publish(
        _buildState(
          status: GameStatus.idle,
          session: null,
          lastGenerationError: error,
        ),
      );
      return;
    }

    final previousSession = backup.session;
    final restoredSession = previousSession?.copyWith(elapsed: backup.elapsed);

    _publish(
      _buildState(
        status: backup.status,
        session: restoredSession,
        lastGenerationError: error,
      ),
    );

    if (backup.resumeTimer &&
        restoredSession != null &&
        !_disposed &&
        _state.status == GameStatus.ready) {
      _timer.start(backup.elapsed, _onTimerTick);
    }
  }

  // ---------------------------------------------------------------------------
  // Timer and status transitions
  // ---------------------------------------------------------------------------

  /// Pauses a ready session and stores the exact elapsed time.
  bool pause() {
    _ensureNotDisposed();
    final session = _state.session;
    if (_state.status != GameStatus.ready || session == null) {
      return false;
    }

    final elapsed = _timer.stop();
    _publish(
      _buildState(
        status: GameStatus.paused,
        session: session.copyWith(elapsed: elapsed),
        lastGenerationError: _state.lastGenerationError,
      ),
    );
    return true;
  }

  /// Resumes a paused session from its stored elapsed time.
  bool resume() {
    _ensureNotDisposed();
    final session = _state.session;
    if (_state.status != GameStatus.paused || session == null) {
      return false;
    }

    _publish(
      _buildState(
        status: GameStatus.ready,
        session: session,
        lastGenerationError: _state.lastGenerationError,
      ),
    );
    if (!_disposed && _state.status == GameStatus.ready) {
      _timer.start(session.elapsed, _onTimerTick);
    }
    return true;
  }

  void _onTimerTick(Duration elapsed) {
    if (_disposed || _state.status != GameStatus.ready) {
      return;
    }
    final session = _state.session;
    if (session == null || elapsed == session.elapsed) {
      return;
    }
    _publishSession(session.copyWith(elapsed: elapsed));
  }

  // ---------------------------------------------------------------------------
  // Board edits, notes, and completion
  // ---------------------------------------------------------------------------

  /// Places a player value. Returns false when the command is not allowed.
  ///
  /// Manually changing a hinted cell removes its hint marker. The hint counter
  /// is historical and is never reduced by this command or by undo.
  bool enterDigit(int index, int digit) {
    _ensureNotDisposed();
    _checkCellIndex(index);
    RangeError.checkValueInInterval(
      digit,
      DigitMask.minDigit,
      DigitMask.maxDigit,
      'digit',
    );

    final session = _state.session;
    if (_state.status != GameStatus.ready || session == null) {
      return false;
    }
    if (session.board.isGivenAt(index) ||
        session.board.valueAt(index) == digit) {
      return false;
    }

    final isMistake = digit != session.solution.valueAt(index);
    final notes = List<int>.of(session.notes)..[index] = DigitMask.none;
    final hintedCells = Set<int>.of(session.hintedCells)..remove(index);
    final updated = session.copyWith(
      board: session.board.withValue(index, digit),
      notes: notes,
      hintedCells: hintedCells,
      mistakes: session.mistakes + (isMistake ? 1 : 0),
    );
    _commitBoardChange(updated);
    return true;
  }

  /// Clears a player value. Givens and non-ready sessions are ignored.
  ///
  /// Clearing a hinted cell removes its hint marker.
  bool clearCell(int index) {
    _ensureNotDisposed();
    _checkCellIndex(index);

    final session = _state.session;
    if (_state.status != GameStatus.ready || session == null) {
      return false;
    }
    if (session.board.isGivenAt(index) || session.board.isEmptyAt(index)) {
      return false;
    }

    final hintedCells = Set<int>.of(session.hintedCells)..remove(index);
    _commitBoardChange(
      session.copyWith(
        board: session.board.clearCell(index),
        hintedCells: hintedCells,
      ),
    );
    return true;
  }

  /// Toggles one candidate note in an empty player cell.
  bool toggleNote(int index, int digit) {
    _ensureNotDisposed();
    _checkCellIndex(index);
    DigitMask.forDigit(digit);

    final session = _state.session;
    if (_state.status != GameStatus.ready || session == null) {
      return false;
    }
    if (session.board.isGivenAt(index) || !session.board.isEmptyAt(index)) {
      return false;
    }

    final currentMask = session.notes[index];
    final nextMask = DigitMask.contains(currentMask, digit)
        ? DigitMask.withoutDigit(currentMask, digit)
        : currentMask | DigitMask.forDigit(digit);
    if (nextMask == currentMask) {
      return false;
    }

    final notes = List<int>.of(session.notes)..[index] = nextMask;
    final updated = session.copyWith(notes: notes);
    _recordSnapshot(updated);
    _publishSession(updated);
    return true;
  }

  /// Replaces every note with the candidates implied by the current board.
  bool applyAutoNotes() {
    _ensureNotDisposed();
    final session = _state.session;
    if (_state.status != GameStatus.ready || session == null) {
      return false;
    }

    final notes = _candidateCalculator.candidateMasks(session.board);
    if (_sameValues(notes, session.notes)) {
      return false;
    }

    final updated = session.copyWith(notes: notes);
    _recordSnapshot(updated);
    _publishSession(updated);
    return true;
  }

  /// Reveals one correct cell and increments the hint counter.
  ///
  /// The hint prefers a forced Tier 1 placement and otherwise reveals the first
  /// empty cell. The counter never decreases through undo.
  GameHint? useHint() {
    _ensureNotDisposed();
    final session = _state.session;
    if (_state.status != GameStatus.ready || session == null) {
      return null;
    }

    final board = session.board;
    final emptyCells = <int>[
      for (var index = 0; index < BoardGeometry.cellCount; index++)
        if (!board.isGivenAt(index) && board.isEmptyAt(index)) index,
    ];
    if (emptyCells.isEmpty) {
      return null;
    }

    var target = emptyCells.first;
    SolvingTechnique? technique;
    final masks = _candidateCalculator.candidateMasks(board);
    final step =
        LogicalTechniques.findNakedSingle(board.values, masks) ??
        LogicalTechniques.findHiddenSingle(board.values, masks);
    if (step != null &&
        board.isEmptyAt(step.cellIndex) &&
        step.digit == session.solution.valueAt(step.cellIndex)) {
      target = step.cellIndex;
      technique = step.technique;
    }

    final digit = session.solution.valueAt(target);
    final notes = List<int>.of(session.notes)..[target] = DigitMask.none;
    final hintedCells = Set<int>.of(session.hintedCells)..add(target);
    final updated = session.copyWith(
      board: board.withValue(target, digit),
      notes: notes,
      hintedCells: hintedCells,
      hintsUsed: session.hintsUsed + 1,
    );
    _commitBoardChange(updated);
    return GameHint(cellIndex: target, digit: digit, technique: technique);
  }

  void _commitBoardChange(GameSession updated) {
    final validation = _validator.validate(updated.board);
    if (!validation.isSolved) {
      _recordSnapshot(updated);
      _publishSession(updated);
      return;
    }

    final elapsed = _timer.stop();
    final completed = updated.copyWith(elapsed: elapsed);
    _recordSnapshot(completed);
    _publish(
      _buildState(
        status: GameStatus.completed,
        session: completed,
        lastGenerationError: _state.lastGenerationError,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Undo and redo
  // ---------------------------------------------------------------------------

  bool undo() {
    _ensureNotDisposed();
    if (_state.status != GameStatus.ready || _historyCursor <= 0) {
      return false;
    }

    _historyCursor -= 1;
    _restoreSnapshot(_history[_historyCursor]);
    return true;
  }

  bool redo() {
    _ensureNotDisposed();
    if (_state.status != GameStatus.ready ||
        _historyCursor >= _history.length - 1) {
      return false;
    }

    _historyCursor += 1;
    _restoreSnapshot(_history[_historyCursor]);
    return true;
  }

  void _restoreSnapshot(_GameSnapshot snapshot) {
    final session = _state.session;
    if (session == null) {
      return;
    }

    _publishSession(
      session.copyWith(
        board: snapshot.board,
        notes: snapshot.notes,
        hintedCells: snapshot.hintedCells,
      ),
    );
  }

  void _resetHistory(GameSession session) {
    _history
      ..clear()
      ..add(_GameSnapshot.fromSession(session));
    _historyCursor = 0;
  }

  void _recordSnapshot(GameSession session) {
    if (_historyCursor + 1 < _history.length) {
      _history.removeRange(_historyCursor + 1, _history.length);
    }
    _history.add(_GameSnapshot.fromSession(session));
    _historyCursor = _history.length - 1;

    if (_history.length > historyLimit) {
      final excess = _history.length - historyLimit;
      _history.removeRange(0, excess);
      _historyCursor -= excess;
    }
  }

  // ---------------------------------------------------------------------------
  // State publishing and disposal
  // ---------------------------------------------------------------------------

  GameState _buildState({
    required GameStatus status,
    required GameSession? session,
    required GameGenerationError? lastGenerationError,
  }) {
    final canEdit = status == GameStatus.ready && session != null;
    return GameState(
      status: status,
      session: session,
      lastGenerationError: lastGenerationError,
      canUndo: canEdit && _historyCursor > 0,
      canRedo: canEdit && _historyCursor < _history.length - 1,
    );
  }

  void _publishSession(GameSession session) {
    _publish(
      _buildState(
        status: _state.status,
        session: session,
        lastGenerationError: _state.lastGenerationError,
      ),
    );
  }

  void _publish(GameState next) {
    if (_disposed) {
      return;
    }
    _state = next;
    for (final listener in List<GameStateListener>.of(_listeners)) {
      try {
        listener(_state);
      } catch (error, stackTrace) {
        _reportListenerError(error, stackTrace);
      }
    }
  }

  void _reportListenerError(Object error, StackTrace stackTrace) {
    final handler = _listenerErrorHandler;
    if (handler == null) {
      Zone.current.handleUncaughtError(error, stackTrace);
      return;
    }
    try {
      handler(error, stackTrace);
    } catch (handlerError, handlerStackTrace) {
      Zone.current.handleUncaughtError(handlerError, handlerStackTrace);
    }
  }

  /// Cancels any running generation, stops the timer, and disposes the
  /// injected generation service. Idempotent.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }

    _disposed = true;
    _requestId += 1;
    _listeners.clear();
    _timer.dispose();

    final task = _task;
    _task = null;
    _backup = null;
    task?.cancel();

    await _generationService.dispose();
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError('The game controller has been disposed.');
    }
  }

  void _checkCellIndex(int index) {
    RangeError.checkValueInInterval(
      index,
      0,
      BoardGeometry.cellCount - 1,
      'index',
    );
  }
}

final class _GenerationBackup {
  const _GenerationBackup({
    required this.status,
    required this.session,
    required this.elapsed,
    required this.resumeTimer,
  });

  final GameStatus status;
  final GameSession? session;
  final Duration elapsed;
  final bool resumeTimer;
}

final class _GameSnapshot {
  const _GameSnapshot({
    required this.board,
    required this.notes,
    required this.hintedCells,
  });

  factory _GameSnapshot.fromSession(GameSession session) {
    return _GameSnapshot(
      board: session.board,
      notes: session.notes,
      hintedCells: session.hintedCells,
    );
  }

  final SudokuBoard board;
  final List<int> notes;
  final Set<int> hintedCells;
}

bool _sameValues(List<int> first, List<int> second) {
  if (first.length != second.length) {
    return false;
  }
  for (var index = 0; index < first.length; index++) {
    if (first[index] != second[index]) {
      return false;
    }
  }
  return true;
}

final Random _random = Random();

int _randomSeed() => _random.nextInt(0x7fffffff);

int _sessionSerial = 0;

String _newSessionId() {
  _sessionSerial += 1;
  return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-'
      '${_sessionSerial.toRadixString(36)}';
}
