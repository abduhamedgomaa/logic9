import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/domain/sudoku/digit_mask.dart';
import 'package:logic9/domain/sudoku/techniques.dart';

List<int> emptyValues() => List<int>.filled(81, 0);

List<int> allMasks() => List<int>.filled(81, DigitMask.all);

int maskOf(Iterable<int> digits) {
  var mask = DigitMask.none;
  for (final digit in digits) {
    mask |= DigitMask.forDigit(digit);
  }
  return mask;
}

void removeDigit(List<int> masks, Iterable<int> cells, int digit) {
  final bit = DigitMask.forDigit(digit);
  for (final cell in cells) {
    masks[cell] &= ~bit;
  }
}

Matcher eliminationsOf(Map<int, Iterable<int>> expected) {
  final expectedList = <CandidateElimination>[
    for (final entry in expected.entries)
      for (final digit in entry.value) CandidateElimination(entry.key, digit),
  ];
  return unorderedEquals(expectedList);
}

void main() {
  group('LogicalTechniques T1', () {
    test('finds a naked single and rejects a board without one', () {
      final values = emptyValues();
      final masks = allMasks();
      masks[0] = maskOf([5]);

      final step = LogicalTechniques.findNakedSingle(values, masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.nakedSingle);
      expect(step.cellIndex, 0);
      expect(step.digit, 5);

      expect(LogicalTechniques.findNakedSingle(values, allMasks()), isNull);
    });

    test('finds a hidden single in a row', () {
      final values = emptyValues();
      final masks = allMasks();
      removeDigit(masks, [0, 1, 2, 4, 5, 6, 7, 8], 4);

      final step = LogicalTechniques.findHiddenSingle(values, masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.hiddenSingle);
      expect(step.cellIndex, 3);
      expect(step.digit, 4);
    });

    test('does not report a hidden single when two cells can hold it', () {
      final masks = allMasks();
      removeDigit(masks, [0, 1, 2, 5, 6, 7, 8], 4);

      expect(LogicalTechniques.findHiddenSingle(emptyValues(), masks), isNull);
    });
  });

  group('LogicalTechniques T2', () {
    test('finds a pointing elimination outside the box row', () {
      final masks = allMasks();
      removeDigit(masks, [2, 9, 10, 11, 18, 19, 20], 5);

      final step = LogicalTechniques.findPointing(masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.pointing);
      expect(
        step.eliminations,
        eliminationsOf({
          for (var i = 3; i <= 8; i++) i: [5],
        }),
      );
    });

    test(
      'does not report pointing when positions span two rows and columns',
      () {
        final masks = allMasks();
        removeDigit(masks, [1, 2, 9, 11, 18, 19, 20], 5);

        expect(LogicalTechniques.findPointing(masks), isNull);
      },
    );

    test('finds a claiming elimination in the box', () {
      final masks = allMasks();
      removeDigit(masks, [2, 3, 4, 5, 6, 7, 8], 5);

      final step = LogicalTechniques.findClaiming(masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.claiming);
      expect(
        step.eliminations,
        eliminationsOf({
          9: [5],
          10: [5],
          11: [5],
          18: [5],
          19: [5],
          20: [5],
        }),
      );
    });

    test('does not report claiming when positions span two boxes', () {
      final masks = allMasks();
      removeDigit(masks, [1, 2, 4, 5, 6, 7, 8], 5);

      expect(LogicalTechniques.findClaiming(masks), isNull);
    });

    test('finds a naked pair and removes only its digits', () {
      final masks = allMasks();
      masks[0] = maskOf([2, 7]);
      masks[1] = maskOf([2, 7]);

      final step = LogicalTechniques.findNakedPair(masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.nakedPair);
      expect(
        step.eliminations,
        eliminationsOf({
          for (var i = 2; i <= 8; i++) i: [2, 7],
        }),
      );
    });

    test('does not report a naked pair for different two-candidate cells', () {
      final masks = allMasks();
      masks[0] = maskOf([2, 7]);
      masks[1] = maskOf([2, 8]);

      expect(LogicalTechniques.findNakedPair(masks), isNull);
    });

    test('finds a hidden pair and restricts only its two cells', () {
      final masks = allMasks();
      final other = maskOf([1, 2, 4, 5, 7, 8, 9]);
      for (var index = 1; index <= 8; index++) {
        masks[index] = other;
      }
      masks[0] = maskOf([1, 3, 6]);
      masks[2] = maskOf([2, 3, 6]);

      final step = LogicalTechniques.findHiddenPair(masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.hiddenPair);
      expect(
        step.eliminations,
        eliminationsOf({
          0: [1],
          2: [2],
        }),
      );
    });

    test(
      'does not report a hidden pair when one digit occurs in a third cell',
      () {
        final masks = allMasks();
        final other = maskOf([1, 2, 4, 5, 7, 8, 9]);
        for (var index = 1; index <= 8; index++) {
          masks[index] = other;
        }
        masks[0] = maskOf([1, 3, 6]);
        masks[2] = maskOf([2, 3, 6]);
        masks[4] = maskOf([1, 4, 6]);

        expect(LogicalTechniques.findHiddenPair(masks), isNull);
      },
    );
  });

  group('LogicalTechniques T3', () {
    test('finds a naked triple and removes its union', () {
      final masks = allMasks();
      masks[0] = maskOf([1, 2]);
      masks[1] = maskOf([2, 3]);
      masks[2] = maskOf([1, 3]);

      final step = LogicalTechniques.findNakedTriple(masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.nakedTriple);
      expect(
        step.eliminations,
        eliminationsOf({
          for (var i = 3; i <= 8; i++) i: [1, 2, 3],
        }),
      );
    });

    test('does not treat a pair as a naked triple', () {
      final masks = allMasks();
      masks[0] = maskOf([1, 2]);
      masks[1] = maskOf([1, 2]);

      expect(LogicalTechniques.findNakedTriple(masks), isNull);
    });

    test('finds a hidden triple and removes unrelated candidates', () {
      final masks = allMasks();
      final other = maskOf([2, 3, 5, 6, 8, 9]);
      for (var index = 0; index <= 8; index++) {
        masks[index] = other;
      }
      masks[0] = maskOf([1, 2, 7]);
      masks[3] = maskOf([1, 4, 8]);
      masks[5] = maskOf([4, 7, 9]);

      final step = LogicalTechniques.findHiddenTriple(masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.hiddenTriple);
      expect(
        step.eliminations,
        eliminationsOf({
          0: [2],
          3: [8],
          5: [9],
        }),
      );
    });

    test(
      'does not report a hidden triple when occurrences span four cells',
      () {
        final masks = allMasks();
        final other = maskOf([2, 3, 5, 6, 8, 9]);
        for (var index = 0; index <= 8; index++) {
          masks[index] = other;
        }
        masks[0] = maskOf([1, 2, 7]);
        masks[3] = maskOf([1, 4, 8]);
        masks[5] = maskOf([4, 7, 9]);
        masks[6] = maskOf([2, 3, 7, 9]);

        expect(LogicalTechniques.findHiddenTriple(masks), isNull);
      },
    );

    test('finds a row X-Wing and removes the digit from both columns', () {
      final masks = allMasks();
      removeDigit(masks, [2, 3, 4, 5, 6, 7, 8], 5);
      removeDigit(masks, [38, 39, 40, 41, 42, 43, 44], 5);

      final step = LogicalTechniques.findXWing(masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.xWing);
      expect(
        step.eliminations,
        eliminationsOf({
          9: [5],
          18: [5],
          27: [5],
          45: [5],
          54: [5],
          63: [5],
          72: [5],
          10: [5],
          19: [5],
          28: [5],
          46: [5],
          55: [5],
          64: [5],
          73: [5],
        }),
      );
    });

    test('finds a column X-Wing and removes the digit from both rows', () {
      final masks = allMasks();
      removeDigit(masks, [10, 19, 28, 46, 55, 64, 73], 5);
      removeDigit(masks, [16, 25, 34, 52, 61, 70, 79], 5);

      final step = LogicalTechniques.findXWing(masks);
      expect(step, isNotNull);
      expect(step!.technique, SolvingTechnique.xWing);
      expect(
        step.eliminations,
        eliminationsOf({
          0: [5],
          2: [5],
          3: [5],
          4: [5],
          5: [5],
          6: [5],
          8: [5],
          36: [5],
          38: [5],
          39: [5],
          40: [5],
          41: [5],
          42: [5],
          44: [5],
        }),
      );
    });

    test('does not report an X-Wing without matching rows', () {
      final masks = allMasks();
      removeDigit(masks, [2, 3, 4, 5, 6, 7, 8], 5);
      removeDigit(masks, [38, 39, 40, 41, 42, 43, 44], 5);
      masks[36] &= ~DigitMask.forDigit(5);
      masks[37] |= DigitMask.forDigit(5);

      expect(LogicalTechniques.findXWing(masks), isNull);
    });
  });
}
