import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/digit_mask.dart';

void main() {
  group('DigitMask', () {
    test('defines the nine-digit mask', () {
      expect(DigitMask.none, 0);
      expect(DigitMask.all, 0x1FF);
      expect(DigitMask.count(DigitMask.all), 9);
      expect(DigitMask.toDigits(DigitMask.all), [1, 2, 3, 4, 5, 6, 7, 8, 9]);
    });

    test('creates and inspects individual digit masks', () {
      for (var digit = 1; digit <= 9; digit++) {
        final mask = DigitMask.forDigit(digit);
        expect(DigitMask.contains(mask, digit), isTrue);
        expect(DigitMask.count(mask), 1);
        expect(DigitMask.toDigits(mask), [digit]);
      }
      expect(DigitMask.contains(DigitMask.forDigit(3), 4), isFalse);
    });

    test('removes a digit from a mask', () {
      final mask = DigitMask.forDigit(1) | DigitMask.forDigit(5);
      expect(DigitMask.toDigits(mask), [1, 5]);
      expect(DigitMask.toDigits(DigitMask.withoutDigit(mask, 1)), [5]);
      expect(DigitMask.withoutDigit(mask, 9), mask);
    });

    test('counts bits in mixed masks', () {
      expect(DigitMask.count(0), 0);
      expect(DigitMask.count(0x2A), 3);
      expect(
        DigitMask.count(
          DigitMask.forDigit(2) | DigitMask.forDigit(4) | DigitMask.forDigit(9),
        ),
        3,
      );
    });

    test('rejects invalid digits', () {
      expect(() => DigitMask.forDigit(0), throwsRangeError);
      expect(() => DigitMask.forDigit(10), throwsRangeError);
      expect(() => DigitMask.contains(0, 0), throwsRangeError);
      expect(() => DigitMask.withoutDigit(0, 10), throwsRangeError);
    });
  });
}
