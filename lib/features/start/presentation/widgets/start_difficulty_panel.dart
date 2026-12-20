import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../application/game/game_state.dart';
import '../../../../domain/sudoku/difficulty.dart';
import '../../../../shared/sound/app_sounds.dart';
import '../../../../shared/widgets/soft_pressable.dart';
import '../../../game/presentation/game_strings.dart';
import 'start_error_strip.dart';

/// Difficulty section: a title, four equal premium tiles in a 2×2 grid, an
/// optional inline error, and one primary action below them.
///
/// It deliberately avoids wrapping everything in a single card — the tiles and
/// the button are the interface, not a list of controls inside one surface.
class StartDifficultyPanel extends StatelessWidget {
  const StartDifficultyPanel({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.onStart,
    required this.onRetry,
    this.generationError,
    this.compact = false,
  });

  final DifficultyLevel selected;
  final ValueChanged<DifficultyLevel> onChanged;
  final VoidCallback onStart;
  final VoidCallback onRetry;
  final GameGenerationError? generationError;
  final bool compact;

  static const Map<DifficultyLevel, String> _labels = <DifficultyLevel, String>{
    DifficultyLevel.easy: GameStrings.easyLevel,
    DifficultyLevel.medium: GameStrings.mediumLevel,
    DifficultyLevel.hard: GameStrings.hardLevel,
    DifficultyLevel.expert: GameStrings.expertLevel,
  };

  static const Map<DifficultyLevel, String> _descriptions =
      <DifficultyLevel, String>{
        DifficultyLevel.easy: GameStrings.easyDescription,
        DifficultyLevel.medium: GameStrings.mediumDescription,
        DifficultyLevel.hard: GameStrings.hardDescription,
        DifficultyLevel.expert: GameStrings.expertDescription,
      };

  static const Map<DifficultyLevel, String> _challenges =
      <DifficultyLevel, String>{
        DifficultyLevel.easy: GameStrings.easyChallenge,
        DifficultyLevel.medium: GameStrings.mediumChallenge,
        DifficultyLevel.hard: GameStrings.hardChallenge,
        DifficultyLevel.expert: GameStrings.expertChallenge,
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const levels = DifficultyLevel.values;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            GameStrings.challengeTitle,
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.primaryText,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        for (var row = 0; row < 2; row++) ...<Widget>[
          if (row > 0) SizedBox(height: compact ? 6 : 8),
          Row(
            children: <Widget>[
              for (var column = 0; column < 2; column++) ...<Widget>[
                if (column > 0) SizedBox(width: compact ? 6 : 8),
                Expanded(
                  child: _LevelTile(
                    level: levels[row * 2 + column],
                    number: row * 2 + column + 1,
                    selected: levels[row * 2 + column] == selected,
                    compact: compact,
                    onTap: () => onChanged(levels[row * 2 + column]),
                  ),
                ),
              ],
            ],
          ),
        ],
        if (generationError != null) ...<Widget>[
          SizedBox(height: compact ? 6 : 10),
          StartErrorStrip(error: generationError!, onRetry: onRetry),
        ],
        SizedBox(height: compact ? 8 : 12),
        SizedBox(
          height: compact ? 48 : 56,
          child: FilledButton(
            key: const Key('start-game-button'),
            onPressed: AppSounds.pressed(onStart),
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(GameStrings.startGame),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_back_rounded, size: 18),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.level,
    required this.number,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final DifficultyLevel level;
  final int number;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final label = StartDifficultyPanel._labels[level] ?? '';
    final description = StartDifficultyPanel._descriptions[level] ?? '';
    final challenge = StartDifficultyPanel._challenges[level] ?? label;

    return SoftPressable(
      key: Key('difficulty-${level.name}'),
      onTap: onTap,
      semanticLabel: challenge,
      radius: 18,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 8 : 10,
      ),
      backgroundColor: selected ? AppColors.lavender : AppColors.surface,
      borderColor: selected
          ? AppColors.primaryText.withValues(alpha: 0.22)
          : AppColors.cellBorder,
      child: SizedBox(
        height: compact ? 72 : 88,
        child: Row(
          children: <Widget>[
            _NumberBadge(number: number, selected: selected, compact: compact),
            SizedBox(width: compact ? 6 : 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.primaryText,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: compact ? 2 : 4),
                  Text(
                    description,
                    maxLines: compact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: compact ? 4 : 6),
            Opacity(
              opacity: selected ? 1 : 0,
              child: Container(
                width: compact ? 18 : 22,
                height: compact ? 18 : 22,
                decoration: const BoxDecoration(
                  color: AppColors.sage,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: compact ? 12 : 14,
                  color: AppColors.playerText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberBadge extends StatelessWidget {
  const _NumberBadge({
    required this.number,
    required this.selected,
    required this.compact,
  });

  final int number;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final size = compact ? 18.0 : 22.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? AppColors.sage : AppColors.background,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.cellBorder),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$number',
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.secondaryText,
              fontWeight: FontWeight.w700,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
