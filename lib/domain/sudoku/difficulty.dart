/// Difficulty levels and their clue-count contract.
enum DifficultyLevel { easy, medium, hard, expert }

extension DifficultyLevelRules on DifficultyLevel {
  /// The preferred clue count for this level.
  int get preferredClueCount {
    return switch (this) {
      DifficultyLevel.easy => 40,
      DifficultyLevel.medium => 32,
      DifficultyLevel.hard => 27,
      DifficultyLevel.expert => 24,
    };
  }

  int get minClueCount {
    return switch (this) {
      DifficultyLevel.easy => 36,
      DifficultyLevel.medium => 30,
      DifficultyLevel.hard => 26,
      DifficultyLevel.expert => 22,
    };
  }

  int get maxClueCount {
    return switch (this) {
      DifficultyLevel.easy => 45,
      DifficultyLevel.medium => 35,
      DifficultyLevel.hard => 29,
      DifficultyLevel.expert => 25,
    };
  }

  bool allowsClueCount(int count) {
    return count >= minClueCount && count <= maxClueCount;
  }
}
