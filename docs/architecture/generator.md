# Sudoku Generator — v1

`SudokuGenerator` produces a unique puzzle for a requested difficulty. It is
pure Dart and does not depend on Flutter, storage, or the game layer.

## Versions

- `SudokuGenerator.generatorVersion = 1`
- `SudokuGenerator.rngVersion = 1`
- `DifficultyClassifier.currentVersion = 1`

A generated puzzle records the generator and classifier versions so a later
algorithm change is distinguishable from a seed collision.

## Determinism

- The caller supplies a 32-bit seed. The generator never reads the clock or
  uses `dart:math Random`.
- Every content-affecting random choice uses `XorShift32` and its custom
  Fisher–Yates shuffle.
- A retry inside one `generate()` call continues the same PRNG stream.
- Separate calls start a fresh PRNG from the supplied seed, so generator
  instances do not share state.
- Seed `0` is mapped to the documented fallback seed `0x9E3779B9`.

The same seed, generator version, classifier version, and PRNG version produce
the same puzzle, solution, clue count, and classification.

## Configuration

```dart
GenerationConfig(
  difficulty: DifficultyLevel.hard,
  maxAttempts: 100,
  timeLimit: const Duration(seconds: 10),
  maxSearchSteps: 20000,
)
```

| Field | Default | Meaning |
|---|---:|---|
| `maxAttempts` | 100 | Maximum full generation attempts. Must be positive. |
| `timeLimit` | 10 seconds | Wall-clock budget for the whole call. Must be positive. |
| `maxSearchSteps` | 20000 | Local-search budget for the Medium and Hard strategies. Must be positive. Ignored by Easy and Expert. |
| `maxSearchNodes` | `null` | Deterministic total node cap for the whole call. Must be positive when provided. Disabled until calibration. |

`maxSearchNodes` is deliberately unset by default. The domain records node and
time usage on every result; the production cap will be chosen only after the
calibration plan below has run on the hardest seeds.

## Pipeline

1. Build a complete valid solution grid by transforming a base pattern with
   seeded digit, band, stack, row, column, and transpose permutations.
2. Shuffle all 81 cell positions and remove clues while a unique solution
   remains.
3. Apply the difficulty gate:
   - Easy: first candidate in 36–45 clues that is solved by Tier 1 only.
   - Medium: the dedicated local-search strategy below.
   - Hard: the dedicated local-search strategy below.
   - Expert: first candidate in 22–25 clues that remains unsolved after Tier 3
     and has exactly one solution.
4. Reject any candidate that does not match the requested level exactly. The
   generator retries; it never relabels a puzzle.

### Medium local search

On some solution grids every 30–35-clue candidate reached by direct digging is
either Easy or Expert; the Tier 2 band is narrow. The Medium strategy therefore
uses a local search:

1. Dig a unique puzzle down to 32 clues. Check the 35–32 clue states during the
   dig and return immediately when one is already Medium.
2. Score the 32-clue state with the logical solver:
   - Medium (solved, Tier 2 used, Tier 3 unused): `100000`
   - Hard (solved with Tier 3): `5000`
   - Easy (solved with Tier 1 only): `1000`
   - Expert stalled after Tier 3: `500 + filled * 10`
   - Expert stalled before Tier 3: `100 + filled * 10`
3. Repeatedly swap one clue for one empty cell. A swap is considered only when
   it preserves uniqueness. Accept it with the Metropolis rule.
4. Stop when a Medium state is found or `maxSearchSteps` is exhausted.
5. Re-run the full `DifficultyClassifier` gate before returning the puzzle.

The clue count stays at 32 during the walk, inside the allowed 30–35 range.

### Hard local search

Hard puzzles sit at the boundary between "solved by Tier 3" and Expert. Direct
digging rarely lands there, so the Hard strategy is:

1. Dig a unique puzzle down to 29 clues.
2. Score the state with the logical solver:
   - Hard (solved and Tier 3 used): `100000`
   - Expert stalled after Tier 3: `1000 + filled * 10`
   - Expert stalled before Tier 3: `100 + filled * 10`
   - Medium: `10`
   - Easy: `0`
3. Repeatedly swap one clue for one empty cell. A swap is considered only when
   it preserves uniqueness. Accept it with the Metropolis rule
   `candidate.score >= current.score ||
   rng.nextInt(current.score + candidate.score + 1) < candidate.score`.
4. Stop when a Hard state is found or `maxSearchSteps` is exhausted.
5. Greedily remove clues toward the preferred 27 while the puzzle stays
   logically solved by Tier 3 and unique.
6. Re-run the full `DifficultyClassifier` gate before returning the puzzle.

The final gate is mandatory: local-search scores are a guide, not a substitute
for the classifier contract.

## Search budget and aborts

`generate()` creates exactly one `GenerationSearchBudget` per call and passes
it to every solver, logical-solver, and classifier operation in that call.

| Location | Budget check |
|---|---|
| `SudokuSolver` backtracking | every 256 nodes |
| `LogicalSolver` technique loop | every step |
| Medium/Hard local search | every 32 steps |
| Clue removal and Hard reduction | every removal |
| Classifier | delegates to both solvers above |

Fixed-size work is not interruptible because it is bounded by the board:
validation, candidate calculation, individual technique detectors, and solution
grid construction. No unbounded search or multi-step loop bypasses the budget.

Exhaustion returns a typed abort:

- `SolutionSearchAborted`
- `LogicalSolveAborted`
- `ClassificationAborted`

An abort is never interpreted as zero solutions, multiple solutions, a logical
stall, or an Expert classification. It discards the current attempt and ends the
whole `generate()` call with `timedOut` or `searchBudgetExhausted`. The
generator never continues to another attempt after an abort, because that would
consume the PRNG differently and break determinism.

The legacy unbounded APIs (`countSolutions`, `solve`, `LogicalSolver.solve`)
remain for callers that do not need limits. Generation and classification never
use them.

## Metrics and calibration

`GenerationSuccess.searchNodes` and `GenerationFailure.searchNodes` report the
backtracking nodes consumed by the whole call. `elapsed` reports wall time.
`dart run tool/benchmark.dart` prints both per seed and in the summary.

Calibration plan, before setting `maxSearchNodes`:

1. Run the benchmark and nightly seed set with `maxSearchNodes` unset and a
   generous `timeLimit` (30 seconds).
2. Record `searchNodes` and elapsed time per seed, per difficulty. Focus on
   Hard and Expert, which dominate the tail.
3. Compute p50, p95, p99, and max nodes for successful calls.
4. Choose a cap above the observed maximum with a safety factor (for example,
   2× max or 3× p99, whichever is larger), rounded up.
5. Re-run the 200-seed nightly diversity check for at least two consecutive
   runs. Any successful call above the cap means the cap is too low.
6. Only then set the default. Until then it stays `null`.

Node counts are device-independent; elapsed times are not. Calibration therefore
uses nodes for the cap and time only as a diagnostic.

## Results

`generate()` returns a sealed `GenerationResult`:

- `GenerationSuccess` contains the puzzle, solution, level, seed, versions,
  attempts, elapsed time, and consumed search nodes.
- `GenerationFailure` contains the requested difficulty, seed, attempts, elapsed
  time, and consumed search nodes, plus one of:
  - `GenerationFailureReason.attemptsExhausted`
  - `GenerationFailureReason.timedOut`
  - `GenerationFailureReason.searchBudgetExhausted`

A failure is never converted into a different level.

## Tests and benchmarks

- `test/unit/sudoku/generator_test.dart`: validity, uniqueness, solver
  agreement, level requirements, determinism, Expert behavior, typed failures,
  budget boundaries, the Medium nightly regression seeds, and Hard performance.
- `test/unit/sudoku/seed_diversity_test.dart`: 25-seed statistical sample per
  difficulty.
- `dart run tool/benchmark.dart 1 2 3 4 5`: generation and classification
  benchmark. It exits non-zero on a generation failure or level mismatch.
- `dart run tool/seed_diversity.dart --seeds=200`: nightly 200-seed diversity
  check. It exits non-zero below the documented 95% threshold.
