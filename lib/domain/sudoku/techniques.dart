import 'board_geometry.dart';
import 'digit_mask.dart';

enum TechniqueTier { tier1, tier2, tier3 }

enum SolvingTechnique {
  nakedSingle(TechniqueTier.tier1),
  hiddenSingle(TechniqueTier.tier1),
  pointing(TechniqueTier.tier2),
  claiming(TechniqueTier.tier2),
  nakedPair(TechniqueTier.tier2),
  hiddenPair(TechniqueTier.tier2),
  nakedTriple(TechniqueTier.tier3),
  hiddenTriple(TechniqueTier.tier3),
  xWing(TechniqueTier.tier3);

  const SolvingTechnique(this.tier);

  final TechniqueTier tier;
}

sealed class LogicalStep {
  const LogicalStep({required this.technique});

  final SolvingTechnique technique;
}

final class PlacementStep extends LogicalStep {
  const PlacementStep({
    required super.technique,
    required this.cellIndex,
    required this.digit,
  });

  final int cellIndex;
  final int digit;
}

final class CandidateElimination {
  const CandidateElimination(this.cellIndex, this.digit);

  final int cellIndex;
  final int digit;

  @override
  bool operator ==(Object other) {
    return other is CandidateElimination &&
        other.cellIndex == cellIndex &&
        other.digit == digit;
  }

  @override
  int get hashCode => Object.hash(cellIndex, digit);

  @override
  String toString() => 'CandidateElimination($cellIndex, $digit)';
}

final class EliminationStep extends LogicalStep {
  EliminationStep({
    required super.technique,
    required Iterable<CandidateElimination> eliminations,
  }) : eliminations = List<CandidateElimination>.unmodifiable(eliminations);

  final List<CandidateElimination> eliminations;
}

/// Pure technique detectors over a candidate grid.
///
/// `values` contains 0 for empty cells. `masks` contains the current candidate
/// mask for every cell. The detector methods return a step only when applying
/// it changes the grid. They never mutate their inputs.
abstract final class LogicalTechniques {
  static PlacementStep? findNakedSingle(List<int> values, List<int> masks) {
    for (var index = 0; index < BoardGeometry.cellCount; index++) {
      final mask = masks[index];
      if (values[index] == 0 && DigitMask.count(mask) == 1) {
        return PlacementStep(
          technique: SolvingTechnique.nakedSingle,
          cellIndex: index,
          digit: DigitMask.toDigits(mask).single,
        );
      }
    }
    return null;
  }

  static PlacementStep? findHiddenSingle(List<int> values, List<int> masks) {
    for (final unit in BoardGeometry.units) {
      for (
        var digit = DigitMask.minDigit;
        digit <= DigitMask.maxDigit;
        digit++
      ) {
        final positions = _positionsForDigit(masks, unit.cells, digit);
        if (positions.length == 1) {
          return PlacementStep(
            technique: SolvingTechnique.hiddenSingle,
            cellIndex: positions.single,
            digit: digit,
          );
        }
      }
    }
    return null;
  }

  static EliminationStep? findPointing(List<int> masks) {
    for (var boxIndex = 0; boxIndex < BoardGeometry.size; boxIndex++) {
      final boxCells = BoardGeometry.boxes[boxIndex];
      for (
        var digit = DigitMask.minDigit;
        digit <= DigitMask.maxDigit;
        digit++
      ) {
        final positions = _positionsForDigit(masks, boxCells, digit);
        if (positions.length < 2) {
          continue;
        }

        final rows = positions.map(BoardGeometry.rowOf).toSet();
        final columns = positions.map(BoardGeometry.columnOf).toSet();

        if (rows.length == 1) {
          final eliminations = _eliminateOutside(
            masks: masks,
            digit: digit,
            line: BoardGeometry.rows[rows.single],
            excluded: boxCells,
          );
          if (eliminations.isNotEmpty) {
            return EliminationStep(
              technique: SolvingTechnique.pointing,
              eliminations: eliminations,
            );
          }
        } else if (columns.length == 1) {
          final eliminations = _eliminateOutside(
            masks: masks,
            digit: digit,
            line: BoardGeometry.columns[columns.single],
            excluded: boxCells,
          );
          if (eliminations.isNotEmpty) {
            return EliminationStep(
              technique: SolvingTechnique.pointing,
              eliminations: eliminations,
            );
          }
        }
      }
    }
    return null;
  }

  static EliminationStep? findClaiming(List<int> masks) {
    for (final unit in BoardGeometry.units) {
      if (unit.type == UnitType.box) {
        continue;
      }
      for (
        var digit = DigitMask.minDigit;
        digit <= DigitMask.maxDigit;
        digit++
      ) {
        final positions = _positionsForDigit(masks, unit.cells, digit);
        if (positions.length < 2) {
          continue;
        }

        final boxes = positions.map(BoardGeometry.boxOf).toSet();
        if (boxes.length != 1) {
          continue;
        }

        final boxCells = BoardGeometry.boxes[boxes.single];
        final eliminations = _eliminateOutside(
          masks: masks,
          digit: digit,
          line: boxCells,
          excluded: unit.cells,
        );
        if (eliminations.isNotEmpty) {
          return EliminationStep(
            technique: SolvingTechnique.claiming,
            eliminations: eliminations,
          );
        }
      }
    }
    return null;
  }

  static EliminationStep? findNakedPair(List<int> masks) {
    for (final unit in BoardGeometry.units) {
      final cells = unit.cells;
      for (var first = 0; first < cells.length; first++) {
        final firstMask = masks[cells[first]];
        if (DigitMask.count(firstMask) != 2) {
          continue;
        }
        for (var second = first + 1; second < cells.length; second++) {
          if (masks[cells[second]] != firstMask) {
            continue;
          }

          final eliminations = <CandidateElimination>[];
          for (var other = 0; other < cells.length; other++) {
            if (other == first || other == second) {
              continue;
            }
            final otherMask = masks[cells[other]];
            final removed = otherMask & firstMask;
            if (removed == 0) {
              continue;
            }
            for (final digit in DigitMask.toDigits(removed)) {
              eliminations.add(CandidateElimination(cells[other], digit));
            }
          }

          if (eliminations.isNotEmpty) {
            return EliminationStep(
              technique: SolvingTechnique.nakedPair,
              eliminations: eliminations,
            );
          }
        }
      }
    }
    return null;
  }

  static EliminationStep? findHiddenPair(List<int> masks) {
    for (final unit in BoardGeometry.units) {
      final positions = _digitPositions(masks, unit.cells);
      for (
        var first = DigitMask.minDigit;
        first < DigitMask.maxDigit;
        first++
      ) {
        final firstCells = positions[first];
        if (firstCells.length != 2) {
          continue;
        }
        for (var second = first + 1; second <= DigitMask.maxDigit; second++) {
          final secondCells = positions[second];
          if (!_sameCells(firstCells, secondCells)) {
            continue;
          }

          final allowedMask =
              DigitMask.forDigit(first) | DigitMask.forDigit(second);
          final eliminations = <CandidateElimination>[];
          for (final cell in firstCells) {
            final removed = masks[cell] & ~allowedMask;
            for (final digit in DigitMask.toDigits(removed)) {
              eliminations.add(CandidateElimination(cell, digit));
            }
          }

          if (eliminations.isNotEmpty) {
            return EliminationStep(
              technique: SolvingTechnique.hiddenPair,
              eliminations: eliminations,
            );
          }
        }
      }
    }
    return null;
  }

  static EliminationStep? findNakedTriple(List<int> masks) {
    for (final unit in BoardGeometry.units) {
      final cells = unit.cells;
      for (var first = 0; first < cells.length - 2; first++) {
        final firstMask = masks[cells[first]];
        if (firstMask == 0) {
          continue;
        }
        for (var second = first + 1; second < cells.length - 1; second++) {
          final secondMask = masks[cells[second]];
          if (secondMask == 0) {
            continue;
          }
          for (var third = second + 1; third < cells.length; third++) {
            final thirdMask = masks[cells[third]];
            if (thirdMask == 0) {
              continue;
            }

            final union = firstMask | secondMask | thirdMask;
            if (DigitMask.count(union) != 3) {
              continue;
            }

            final eliminations = <CandidateElimination>[];
            for (var other = 0; other < cells.length; other++) {
              if (other == first || other == second || other == third) {
                continue;
              }
              final removed = masks[cells[other]] & union;
              if (removed == 0) {
                continue;
              }
              for (final digit in DigitMask.toDigits(removed)) {
                eliminations.add(CandidateElimination(cells[other], digit));
              }
            }

            if (eliminations.isNotEmpty) {
              return EliminationStep(
                technique: SolvingTechnique.nakedTriple,
                eliminations: eliminations,
              );
            }
          }
        }
      }
    }
    return null;
  }

  static EliminationStep? findHiddenTriple(List<int> masks) {
    for (final unit in BoardGeometry.units) {
      final positions = _digitPositions(masks, unit.cells);
      for (
        var first = DigitMask.minDigit;
        first < DigitMask.maxDigit - 1;
        first++
      ) {
        final firstCells = positions[first];
        if (firstCells.isEmpty) {
          continue;
        }
        for (var second = first + 1; second < DigitMask.maxDigit; second++) {
          final secondCells = positions[second];
          if (secondCells.isEmpty) {
            continue;
          }
          for (var third = second + 1; third <= DigitMask.maxDigit; third++) {
            final thirdCells = positions[third];
            if (thirdCells.isEmpty) {
              continue;
            }

            final cells = <int>{...firstCells, ...secondCells, ...thirdCells};
            if (cells.length != 3) {
              continue;
            }

            final allowedMask =
                DigitMask.forDigit(first) |
                DigitMask.forDigit(second) |
                DigitMask.forDigit(third);
            final sortedCells = cells.toList()..sort();
            final eliminations = <CandidateElimination>[];
            for (final cell in sortedCells) {
              final removed = masks[cell] & ~allowedMask;
              for (final digit in DigitMask.toDigits(removed)) {
                eliminations.add(CandidateElimination(cell, digit));
              }
            }

            if (eliminations.isNotEmpty) {
              return EliminationStep(
                technique: SolvingTechnique.hiddenTriple,
                eliminations: eliminations,
              );
            }
          }
        }
      }
    }
    return null;
  }

  static EliminationStep? findXWing(List<int> masks) {
    for (var digit = DigitMask.minDigit; digit <= DigitMask.maxDigit; digit++) {
      final rowColumns = List<List<int>>.generate(
        BoardGeometry.size,
        (row) => [
          for (final cell in _positionsForDigit(
            masks,
            BoardGeometry.rows[row],
            digit,
          ))
            BoardGeometry.columnOf(cell),
        ],
      );

      for (var first = 0; first < BoardGeometry.size - 1; first++) {
        if (rowColumns[first].length != 2) {
          continue;
        }
        for (var second = first + 1; second < BoardGeometry.size; second++) {
          if (!_sameCells(rowColumns[first], rowColumns[second])) {
            continue;
          }

          final eliminations = <CandidateElimination>[];
          for (final column in rowColumns[first]) {
            for (final cell in BoardGeometry.columns[column]) {
              final row = BoardGeometry.rowOf(cell);
              if (row == first || row == second) {
                continue;
              }
              if (DigitMask.contains(masks[cell], digit)) {
                eliminations.add(CandidateElimination(cell, digit));
              }
            }
          }

          if (eliminations.isNotEmpty) {
            return EliminationStep(
              technique: SolvingTechnique.xWing,
              eliminations: eliminations,
            );
          }
        }
      }
    }

    for (var digit = DigitMask.minDigit; digit <= DigitMask.maxDigit; digit++) {
      final columnRows = List<List<int>>.generate(
        BoardGeometry.size,
        (column) => [
          for (final cell in _positionsForDigit(
            masks,
            BoardGeometry.columns[column],
            digit,
          ))
            BoardGeometry.rowOf(cell),
        ],
      );

      for (var first = 0; first < BoardGeometry.size - 1; first++) {
        if (columnRows[first].length != 2) {
          continue;
        }
        for (var second = first + 1; second < BoardGeometry.size; second++) {
          if (!_sameCells(columnRows[first], columnRows[second])) {
            continue;
          }

          final eliminations = <CandidateElimination>[];
          for (final row in columnRows[first]) {
            for (final cell in BoardGeometry.rows[row]) {
              final column = BoardGeometry.columnOf(cell);
              if (column == first || column == second) {
                continue;
              }
              if (DigitMask.contains(masks[cell], digit)) {
                eliminations.add(CandidateElimination(cell, digit));
              }
            }
          }

          if (eliminations.isNotEmpty) {
            return EliminationStep(
              technique: SolvingTechnique.xWing,
              eliminations: eliminations,
            );
          }
        }
      }
    }

    return null;
  }

  static List<List<int>> _digitPositions(List<int> masks, List<int> cells) {
    return List<List<int>>.generate(
      DigitMask.maxDigit + 1,
      (digit) => digit < DigitMask.minDigit
          ? const <int>[]
          : _positionsForDigit(masks, cells, digit),
    );
  }

  static List<int> _positionsForDigit(
    List<int> masks,
    List<int> cells,
    int digit,
  ) {
    final bit = DigitMask.forDigit(digit);
    final positions = <int>[];
    for (final cell in cells) {
      if ((masks[cell] & bit) != 0) {
        positions.add(cell);
      }
    }
    return positions;
  }

  static List<CandidateElimination> _eliminateOutside({
    required List<int> masks,
    required int digit,
    required List<int> line,
    required List<int> excluded,
  }) {
    final excludedCells = excluded.toSet();
    final eliminations = <CandidateElimination>[];
    for (final cell in line) {
      if (excludedCells.contains(cell)) {
        continue;
      }
      if (DigitMask.contains(masks[cell], digit)) {
        eliminations.add(CandidateElimination(cell, digit));
      }
    }
    return eliminations;
  }

  static bool _sameCells(List<int> first, List<int> second) {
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
}
