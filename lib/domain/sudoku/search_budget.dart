import 'generation_timer.dart';

/// Why a [SearchBudget] stopped accepting work.
enum SearchBudgetExhaustion { none, time, nodes }

/// Cooperative budget shared by every search and classification call that
/// belongs to one generation attempt.
///
/// A budget never changes a search result by itself. Callers must stop and
/// return a typed abort result; they must never interpret exhaustion as zero
/// solutions, as multiple solutions, or as a logical stall.
abstract interface class SearchBudget {
  bool get isExhausted;

  SearchBudgetExhaustion get exhaustion;

  /// Backtracking nodes consumed since the budget was created.
  int get consumedNodes;

  Duration get elapsed;

  /// Accounts for work since the previous check.
  void consumeNodes(int count);
}

/// Budget used when a caller does not need limits or metrics.
final class UnlimitedSearchBudget implements SearchBudget {
  const UnlimitedSearchBudget();

  @override
  bool get isExhausted => false;

  @override
  SearchBudgetExhaustion get exhaustion => SearchBudgetExhaustion.none;

  @override
  int get consumedNodes => 0;

  @override
  Duration get elapsed => Duration.zero;

  @override
  void consumeNodes(int count) {
    if (count < 0) {
      throw ArgumentError.value(
        count,
        'count',
        'The consumed node count must not be negative.',
      );
    }
  }
}

/// Wall-clock budget with an optional deterministic node cap.
///
/// The node cap is optional on purpose: it is disabled until benchmarks on the
/// hardest seeds establish a safe production value.
final class GenerationSearchBudget implements SearchBudget {
  GenerationSearchBudget(
    this._timer, {
    required Duration timeLimit,
    int? maxNodes,
  }) : _timeLimit = timeLimit,
       _maxNodes = maxNodes {
    if (timeLimit.inMicroseconds <= 0) {
      throw ArgumentError.value(
        timeLimit,
        'timeLimit',
        'The time limit must be positive.',
      );
    }
    if (maxNodes != null && maxNodes < 1) {
      throw ArgumentError.value(
        maxNodes,
        'maxNodes',
        'The node limit must be positive when provided.',
      );
    }
  }

  final GenerationTimer _timer;
  final Duration _timeLimit;
  final int? _maxNodes;

  int _consumedNodes = 0;
  SearchBudgetExhaustion _exhaustion = SearchBudgetExhaustion.none;

  @override
  bool get isExhausted {
    if (_exhaustion != SearchBudgetExhaustion.none) {
      return true;
    }
    if (_maxNodes != null && _consumedNodes >= _maxNodes) {
      _exhaustion = SearchBudgetExhaustion.nodes;
      return true;
    }
    if (_timer.elapsed >= _timeLimit) {
      _exhaustion = SearchBudgetExhaustion.time;
      return true;
    }
    return false;
  }

  @override
  SearchBudgetExhaustion get exhaustion => _exhaustion;

  @override
  int get consumedNodes => _consumedNodes;

  @override
  Duration get elapsed => _timer.elapsed;

  @override
  void consumeNodes(int count) {
    if (count < 0) {
      throw ArgumentError.value(
        count,
        'count',
        'The consumed node count must not be negative.',
      );
    }
    _consumedNodes += count;
    if (_exhaustion == SearchBudgetExhaustion.none &&
        _maxNodes != null &&
        _consumedNodes >= _maxNodes) {
      _exhaustion = SearchBudgetExhaustion.nodes;
    }
  }
}
