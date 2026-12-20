# Seed Determinism and Diversity Policy

## Determinism contract

- The generator receives an explicit 32-bit master seed from the application
  layer. It does not call `DateTime.now()` internally.
- The same master seed, generator version, classifier version, and PRNG version
  must produce the same puzzle, solution, clue count, and classification.
- All content-affecting randomness uses the project's deterministic
  `xorshift32` implementation and a custom Fisher–Yates shuffle. It does not use
  `dart:math Random`.
- A generation retry continues the same deterministic PRNG stream. There is no
  shared global PRNG state between generator instances.

## Diversity is statistical, not a mathematical guarantee

Different seeds are not guaranteed to produce different puzzles. The puzzle
space is finite, collisions are possible, and no injective mapping from seeds to
puzzles is claimed or tested. The seed is metadata for reproducibility, not a
proof of uniqueness.

The test suite therefore measures diversity over a fixed sample of seeds and
uses a threshold rather than asserting pairwise inequality for every seed.

## Diversity test parameters

- Use a fixed list of seeds per difficulty. The list is checked into the test
  fixtures so results are reproducible.
- Fast test: 25 seeds per difficulty.
- Nightly tool: 200 seeds per difficulty.
- For every successful generation, compute the puzzle identity from the
  81-character givens string. The solution is stored too and is used in failure
  diagnostics.
- Count distinct puzzle identities among successful generations.
- Required threshold: at least 95% distinct results. With the fast sample, one
  collision is tolerated; the nightly test surfaces more data without making
  ordinary test runs flaky.
- Always assert that at least two distinct results were produced, so a constant
  output is caught even if the larger threshold is suspicious.
- Failure output must include the difficulty, seed, duplicate puzzle prefixes,
  and the successful-generation count.

A collision below the threshold is not automatically a bug in the seeded
algorithm; it is a property of the generated sample and must be investigated.
Test seeds must not be replaced silently to make a failure disappear.

## Additional checks

- Generate the same seed in two independent generator instances and compare
  puzzle, solution, clue count, and classification.
- Run a determinism check in a fresh isolate when the generator is moved to an
  isolate.
- Verify that changing the seed changes the output for the fixed diversity
  sample often enough to satisfy the statistical threshold.
- Record generator and classifier versions with every puzzle so an algorithm
  change is distinguishable from a seed collision.

## Implementation

- Fast test: `test/unit/sudoku/seed_diversity_test.dart` uses the fixed
  `fastDiversitySeeds` list from `test/fixtures/generation_seeds.dart`.
- Nightly tool: `dart run tool/seed_diversity.dart --seeds=200` uses the fixed
  base and count from the same fixture. Pass `--difficulty=hard` to run one
  level, or `--base=<n>` to move the sample without editing the fixture.
- Both report successful count, distinct count, duplicate puzzle prefixes with
  their seeds, and generation failures. Both fail below 95% distinct results or
  when fewer than two distinct puzzles are produced. The fast test and the
  nightly tool also treat a generation failure as a failure, so a seed cannot
  disappear from the sample silently.
