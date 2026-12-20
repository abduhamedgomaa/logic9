import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/rng.dart';

List<int> sequence(int seed, int length) {
  final rng = XorShift32(seed);
  return List<int>.generate(length, (_) => rng.nextUint32());
}

void main() {
  group('XorShift32', () {
    test('produces the same sequence for the same seed', () {
      expect(sequence(123456, 64), sequence(123456, 64));
    });

    test('maps seed zero to the documented fallback seed', () {
      expect(sequence(0, 32), sequence(0x9E3779B9, 32));
    });

    test('produces different sequences for different seeds', () {
      final sequences = <String>{
        for (var seed = 1; seed <= 16; seed++) sequence(seed, 32).join(','),
      };

      expect(sequences.length, 16);
    });

    test('keeps every uint32 value inside the 32-bit range', () {
      final rng = XorShift32(7);

      for (var index = 0; index < 10000; index++) {
        final value = rng.nextUint32();
        expect(value, greaterThanOrEqualTo(0));
        expect(value, lessThanOrEqualTo(0xFFFFFFFF));
      }
    });

    test('nextInt stays inside the requested bound', () {
      final rng = XorShift32(99);

      for (var bound = 1; bound <= 32; bound++) {
        for (var index = 0; index < 500; index++) {
          final value = rng.nextInt(bound);
          expect(value, greaterThanOrEqualTo(0));
          expect(value, lessThan(bound));
        }
      }
    });

    test('nextInt rejects non-positive bounds', () {
      final rng = XorShift32(1);

      expect(() => rng.nextInt(0), throwsArgumentError);
      expect(() => rng.nextInt(-1), throwsArgumentError);
    });

    test('nextBool eventually produces both outcomes', () {
      final rng = XorShift32(42);
      final values = <bool>{
        for (var index = 0; index < 200; index++) rng.nextBool(),
      };

      expect(values, {false, true});
    });

    test('shuffle returns a permutation and is deterministic', () {
      final first = List<int>.generate(20, (index) => index);
      final second = List<int>.generate(20, (index) => index);
      final rng = XorShift32(2026);

      rng.shuffle(first);
      XorShift32(2026).shuffle(second);

      expect(first, second);
      expect(first.toSet(), List<int>.generate(20, (index) => index).toSet());
      expect(first.length, 20);
    });

    test('shuffled leaves the source iterable unchanged', () {
      final source = List<int>.generate(9, (index) => index);
      final result = XorShift32(5).shuffled(source);

      expect(source, List<int>.generate(9, (index) => index));
      expect(result, isNot(same(source)));
      expect(result.toSet(), source.toSet());
    });

    test('shuffle produces many distinct permutations', () {
      final rng = XorShift32(31337);
      final permutations = <String>{};

      for (var trial = 0; trial < 200; trial++) {
        final values = List<int>.generate(9, (index) => index);
        rng.shuffle(values);
        permutations.add(values.join(','));
      }

      expect(permutations.length, greaterThan(150));
    });
  });
}
