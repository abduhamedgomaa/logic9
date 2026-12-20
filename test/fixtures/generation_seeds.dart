/// Fixed seed samples used by the statistical diversity checks.
///
/// These lists are checked into the repository so a diversity result can be
/// reproduced exactly. Seeds must not be replaced silently when a check fails.
library;

/// The fast diversity sample: 25 seeds per difficulty.
const List<int> fastDiversitySeeds = [
  101,
  102,
  103,
  104,
  105,
  106,
  107,
  108,
  109,
  110,
  111,
  112,
  113,
  114,
  115,
  116,
  117,
  118,
  119,
  120,
  121,
  122,
  123,
  124,
  125,
];

/// The first seed used by the 200-seed nightly diversity tool.
const int nightlyDiversitySeedBase = 1001;

/// The number of seeds used per difficulty by the nightly diversity tool.
const int nightlyDiversitySeedCount = 200;

/// Builds the nightly seed sample without relying on wall-clock time.
List<int> nightlyDiversitySeeds({
  int base = nightlyDiversitySeedBase,
  int count = nightlyDiversitySeedCount,
}) {
  return List<int>.unmodifiable(
    List<int>.generate(count, (index) => base + index),
  );
}
