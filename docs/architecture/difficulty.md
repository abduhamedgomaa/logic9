# Sudoku Difficulty Classification — v1

This document is the reference contract for `LogicalSolver` and the difficulty
classifier. The classifier is deterministic and versioned with
`classifierVersion = 1`. Any rule change that can alter a classification must
increment this version.

## Candidate grid

- Every empty cell has a candidate mask of digits 1–9.
- A candidate is present only if the digit does not already appear in the
  cell's row, column, or 3×3 box.
- A unit is one row, one column, or one 3×3 box.
- The logical solver applies techniques in ascending tier order. Within a tier,
  the scan order is fixed and documented below.

## Tier 1 — Easy techniques

### Naked Single

- Definition: a cell has exactly one candidate.
- Effect: place that digit in the cell and remove it from the candidates of all
  peers.
- Test acceptance: with a fixture containing a one-candidate cell, applying the
  technique sets only that cell and removes only the placed digit from peers.
  Unrelated candidates must remain unchanged.

### Hidden Single

- Definition: within a unit, a digit appears in the candidate mask of exactly
  one cell.
- Effect: place that digit in that cell and remove it from the candidates of all
  peers.
- Test acceptance: in a unit fixture where only one cell can contain the digit,
  the technique fills that cell. A fixture with two possible cells must not
  apply it.

## Tier 2 — Medium techniques

### Locked Candidates — Pointing

- Definition: inside a box, all candidate positions of a digit lie in one row or
  one column.
- Effect: remove that digit from the rest of that row or column outside the box.
- Test acceptance: removal occurs only in the expected outside cells; other
  candidates in the box are untouched.

### Locked Candidates — Claiming

- Definition: inside a row or column, all candidate positions of a digit lie in
  one box.
- Effect: remove that digit from the rest of that box outside the row or column.
- Test acceptance: removal occurs only in the expected cells of the box.

### Naked Pair

- Definition: two cells in the same unit have exactly the same two candidates
  (both cells contain exactly those two digits).
- Effect: remove those two digits from every other cell in the unit.
- Test acceptance: the pair cells keep their candidates; only the two digits are
  removed from other cells.

### Hidden Pair

- Definition: two digits each occur in exactly the same two cells of a unit, and
  those two cells form the complete occurrence set for both digits.
- Effect: restrict those two cells to the two digits.
- Test acceptance: only the two cells are restricted; no other cell is changed.

## Tier 3 — Hard techniques

### Naked Triple

- Definition: three cells in the same unit have candidate masks whose union is
  exactly three digits, and every mask is a non-empty subset of that union.
- Effect: remove the union digits from every other cell in the unit.
- Test acceptance: triple cells retain valid candidates; unrelated candidates
  outside the triple remain unchanged. A pair of cells must not be treated as a
  triple.

### Hidden Triple

- Definition: three digits have all their candidate occurrences confined to the
  same three cells of a unit, each digit occurs in at least one of those cells,
  and the union of the three occurrence sets contains exactly three cells.
- Effect: restrict those three cells to the three digits.
- Test acceptance: the three cells lose all other candidates; other cells are
  untouched.

### X-Wing

- Definition: for one digit, two rows each contain exactly two candidate
  positions for that digit, and those positions occupy the same two columns.
  The column-based transpose is also supported.
- Effect: remove the digit from all other cells in the two affected columns
  (for a row X-Wing), or from the two affected rows (for a column X-Wing).
- Test acceptance: both orientations are tested. Finned and sashimi X-Wings are
  out of scope for v1.

## Not supported in v1

- Naked/Hidden Quads.
- Swordfish, Jellyfish, and larger fish.
- XY-Wing, XYZ-Wing, W-Wing.
- Coloring, chains, forcing chains.
- Unique Rectangle and other uniqueness arguments.
- Guessing as a logical technique.

A puzzle that remains unsolved after all supported techniques is classified as
Expert, provided backtracking confirms that it has a solution.

## Level mapping

| Level | Clue target | Allowed clue range | Logical requirement |
|---|---:|---:|---|
| Easy | 40 | 36–45 | Solved using Tier 1 only; no Tier 2 or Tier 3 used |
| Medium | 32 | 30–35 | Solved using Tiers 1–2, with at least one Tier 2 application; no Tier 3 used |
| Hard | 27 | 26–29 | Solved using Tiers 1–3, with at least one Tier 3 application; no search |
| Expert | 24 | 22–25 | Not solved after Tier 3; backtracking confirms a solution |

The clue count alone never determines the level. A generated puzzle is accepted
only when both the clue range and the technique requirement match exactly. If a
candidate is too easy or too hard for the requested level, it is rejected and
the generator retries. A puzzle is never relabeled to hide a generation failure.

## Classifier algorithm

1. Validate the givens and compute the initial candidate grid.
2. Apply the first applicable technique in this order:
   - Tier 1: Naked Single, then Hidden Single.
   - Tier 2: Pointing, Claiming, Naked Pair, then Hidden Pair.
   - Tier 3: Naked Triple, Hidden Triple, then X-Wing.
3. Record every applied technique and its tier.
4. Repeat until solved or no supported technique applies.
5. Classify using the level table above.
6. If the result does not match the requested level, return the candidate as
   rejected. The generator continues with another attempt.

Recording only the highest tier is insufficient; the classifier also records
whether the required tier was actually used and whether the puzzle was fully
solved logically.

## Required tests

- A positive and a negative fixture for every technique listed above.
- Assertions on exact candidate eliminations, not only on the final solution.
- A known puzzle corpus that exercises Tier 1, Tier 2, and Tier 3.
- Generated puzzles must match their requested level and clue range.
- Expert puzzles must remain unsolved after Tier 3 and must be solvable by the
  backtracking solver.
- Same seed and same classifier version must produce the same classification.
- A board already solved must not trigger any technique or produce an invalid
  state.
