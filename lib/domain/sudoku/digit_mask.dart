abstract final class DigitMask {
  static const int none = 0;
  static const int all = 0x1FF;
  static const int minDigit = 1;
  static const int maxDigit = 9;

  static int forDigit(int digit) {
    RangeError.checkValueInInterval(digit, minDigit, maxDigit, 'digit');
    return 1 << (digit - 1);
  }

  static bool contains(int mask, int digit) {
    return (mask & forDigit(digit)) != 0;
  }

  static int withoutDigit(int mask, int digit) {
    return mask & ~forDigit(digit);
  }

  static int count(int mask) {
    var remaining = mask;
    var count = 0;
    while (remaining != 0) {
      remaining &= remaining - 1;
      count++;
    }
    return count;
  }

  static List<int> toDigits(int mask) {
    final digits = <int>[];
    for (var digit = minDigit; digit <= maxDigit; digit++) {
      if ((mask & forDigit(digit)) != 0) {
        digits.add(digit);
      }
    }
    return List<int>.unmodifiable(digits);
  }
}
