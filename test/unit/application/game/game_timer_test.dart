import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/application/game/game_timer.dart';

void main() {
  group('StopwatchGameTimer', () {
    testWidgets('starts from a base, ticks periodically, and stops', (
      tester,
    ) async {
      final timer = StopwatchGameTimer(
        tickInterval: const Duration(milliseconds: 100),
      );
      final updates = <Duration>[];

      timer.start(const Duration(seconds: 3), updates.add);

      expect(timer.isRunning, isTrue);
      expect(timer.elapsed, greaterThanOrEqualTo(const Duration(seconds: 3)));
      expect(updates, isEmpty);

      await tester.pump(const Duration(milliseconds: 100));

      expect(updates, hasLength(1));
      expect(updates.single, greaterThanOrEqualTo(const Duration(seconds: 3)));

      await tester.pump(const Duration(milliseconds: 200));

      expect(updates, hasLength(3));
      for (var index = 1; index < updates.length; index++) {
        expect(updates[index], greaterThanOrEqualTo(updates[index - 1]));
      }

      final stopped = timer.stop();
      expect(timer.isRunning, isFalse);
      expect(stopped, greaterThanOrEqualTo(const Duration(seconds: 3)));
      expect(timer.elapsed, stopped);

      await tester.pump(const Duration(seconds: 1));
      expect(updates, hasLength(3));

      timer.dispose();
    });

    testWidgets('restarting replaces the base and the callback', (
      tester,
    ) async {
      final timer = StopwatchGameTimer(
        tickInterval: const Duration(milliseconds: 100),
      );
      final first = <Duration>[];
      final second = <Duration>[];

      timer.start(const Duration(seconds: 1), first.add);
      await tester.pump(const Duration(milliseconds: 100));
      expect(first, hasLength(1));

      timer.start(const Duration(seconds: 5), second.add);

      expect(timer.isRunning, isTrue);
      expect(timer.elapsed, greaterThanOrEqualTo(const Duration(seconds: 5)));

      await tester.pump(const Duration(milliseconds: 100));

      expect(first, hasLength(1));
      expect(second, hasLength(1));
      expect(second.single, greaterThanOrEqualTo(const Duration(seconds: 5)));

      timer.dispose();
    });

    testWidgets('stop is idempotent and preserves the accumulated time', (
      tester,
    ) async {
      final timer = StopwatchGameTimer(
        tickInterval: const Duration(milliseconds: 100),
      );
      final updates = <Duration>[];

      timer.start(const Duration(seconds: 2), updates.add);
      await tester.pump(const Duration(milliseconds: 100));
      expect(updates, hasLength(1));

      final stopped = timer.stop();
      expect(stopped, greaterThanOrEqualTo(const Duration(seconds: 2)));
      expect(timer.stop(), stopped);
      expect(timer.elapsed, stopped);

      await tester.pump(const Duration(seconds: 1));
      expect(updates, hasLength(1));

      timer.start(stopped, updates.add);
      expect(timer.isRunning, isTrue);
      expect(timer.elapsed, greaterThanOrEqualTo(stopped));

      await tester.pump(const Duration(milliseconds: 100));
      expect(updates, hasLength(2));
      expect(updates.last, greaterThanOrEqualTo(stopped));

      timer.dispose();
    });

    testWidgets('reset stops the timer, clears time, and cancels updates', (
      tester,
    ) async {
      final timer = StopwatchGameTimer(
        tickInterval: const Duration(milliseconds: 100),
      );
      final updates = <Duration>[];

      timer.start(const Duration(seconds: 4), updates.add);
      await tester.pump(const Duration(milliseconds: 100));
      expect(updates, hasLength(1));

      timer.reset();

      expect(timer.isRunning, isFalse);
      expect(timer.elapsed, Duration.zero);

      await tester.pump(const Duration(seconds: 1));

      expect(updates, hasLength(1));
      expect(timer.elapsed, Duration.zero);

      timer.dispose();
    });

    testWidgets('dispose stops the timer and rejects new starts', (
      tester,
    ) async {
      final timer = StopwatchGameTimer(
        tickInterval: const Duration(milliseconds: 100),
      );
      final updates = <Duration>[];

      timer.start(const Duration(seconds: 1), updates.add);
      await tester.pump(const Duration(milliseconds: 100));
      expect(updates, hasLength(1));

      timer.dispose();

      expect(timer.isRunning, isFalse);
      expect(
        () => timer.start(const Duration(seconds: 1), updates.add),
        throwsStateError,
      );

      timer.dispose();
      await tester.pump(const Duration(seconds: 1));

      expect(updates, hasLength(1));
    });

    test('validates the tick interval and the base elapsed time', () {
      expect(
        () => StopwatchGameTimer(tickInterval: Duration.zero),
        throwsArgumentError,
      );
      expect(
        () =>
            StopwatchGameTimer(tickInterval: const Duration(milliseconds: -1)),
        throwsArgumentError,
      );

      final timer = StopwatchGameTimer();
      expect(
        () => timer.start(const Duration(seconds: -1), (_) {}),
        throwsArgumentError,
      );
      timer.dispose();
    });
  });
}
