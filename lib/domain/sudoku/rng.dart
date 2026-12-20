/// Deterministic 32-bit xorshift pseudo-random generator.
///
/// The same seed always produces the same sequence on every platform. This
/// class deliberately does not use `dart:math` so generator results stay
/// reproducible across SDK versions.
final class XorShift32 {
  XorShift32(int seed) : _state = _normalizeSeed(seed);

  static const int _mask = 0xFFFFFFFF;
  static const int _fallbackSeed = 0x9E3779B9;

  int _state;

  int get state => _state;

  int nextUint32() {
    var value = _state;
    value ^= (value << 13) & _mask;
    value ^= value >> 17;
    value ^= (value << 5) & _mask;
    _state = value & _mask;
    return _state;
  }

  /// Returns a uniformly distributed value in `[0, maxExclusive)`.
  int nextInt(int maxExclusive) {
    if (maxExclusive <= 0) {
      throw ArgumentError.value(
        maxExclusive,
        'maxExclusive',
        'The upper bound must be positive.',
      );
    }

    const range = 1 << 32;
    final limit = range - (range % maxExclusive);
    while (true) {
      final value = nextUint32();
      if (value < limit) {
        return value % maxExclusive;
      }
    }
  }

  bool nextBool() => (nextUint32() & 1) == 1;

  void shuffle<T>(List<T> values) {
    for (var index = values.length - 1; index > 0; index--) {
      final other = nextInt(index + 1);
      final value = values[index];
      values[index] = values[other];
      values[other] = value;
    }
  }

  List<T> shuffled<T>(Iterable<T> values) {
    final result = List<T>.of(values);
    shuffle(result);
    return result;
  }

  static int _normalizeSeed(int seed) {
    final value = seed & _mask;
    return value == 0 ? _fallbackSeed : value;
  }
}
