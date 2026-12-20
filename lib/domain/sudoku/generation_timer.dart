/// Wall-clock source used by generation budgets.
abstract interface class GenerationTimer {
  Duration get elapsed;
}

final class SystemGenerationTimer implements GenerationTimer {
  SystemGenerationTimer() {
    _stopwatch.start();
  }

  final Stopwatch _stopwatch = Stopwatch();

  @override
  Duration get elapsed => _stopwatch.elapsed;
}
