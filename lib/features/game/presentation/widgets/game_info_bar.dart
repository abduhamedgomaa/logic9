import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../domain/sudoku/difficulty.dart';
import '../../../../shared/widgets/soft_card.dart';
import '../../../../shared/widgets/soft_pressable.dart';
import '../game_formatters.dart';
import '../game_strings.dart';

/// Compact difficulty, elapsed time, hints count, and Hint button.
class GameInfoBar extends StatelessWidget {
  const GameInfoBar({
    super.key,
    required this.difficulty,
    required this.elapsed,
    required this.hintsUsed,
    required this.canHint,
    required this.onHint,
  });

  final DifficultyLevel difficulty;
  final Duration elapsed;
  final int hintsUsed;
  final bool canHint;
  final VoidCallback onHint;

  @override
  Widget build(BuildContext context) {
    final color = canHint ? AppColors.playerText : AppColors.secondaryText;

    return Row(
      children: <Widget>[
        Expanded(
          child: _InfoTile(
            icon: Icons.tune_rounded,
            label: GameStrings.difficulty,
            value: difficultyLabel(difficulty),
            valueKey: const Key('info-difficulty'),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _InfoTile(
            icon: Icons.schedule_rounded,
            label: GameStrings.time,
            value: formatElapsed(elapsed),
            valueKey: const Key('info-timer'),
            tabular: true,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _InfoTile(
            icon: Icons.lightbulb_outline_rounded,
            label: GameStrings.hintsUsed,
            value: '$hintsUsed',
            valueKey: const Key('info-hints'),
            tabular: true,
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 48,
          child: SoftPressable(
            key: const Key('action-hint'),
            onTap: canHint ? onHint : null,
            semanticLabel: GameStrings.hint,
            radius: 10,
            backgroundColor: canHint
                ? AppColors.lavender
                : AppColors.background.withValues(alpha: 0.6),
            borderColor: canHint ? AppColors.lavender : AppColors.cellBorder,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 16,
                          color: color.withValues(alpha: canHint ? 1 : 0.55),
                        ),
                        Text(
                          GameStrings.hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: color.withValues(
                                  alpha: canHint ? 1 : 0.6,
                                ),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueKey,
    this.tabular = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Key valueKey;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      radius: 10,
      shadows: const <BoxShadow>[],
      child: LayoutBuilder(
        builder: (context, constraints) {
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox(
              width: constraints.maxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(icon, size: 12, color: AppColors.secondaryText),
                      const SizedBox(width: 3),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: AppColors.secondaryText,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      value,
                      key: valueKey,
                      maxLines: 1,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabular
                            ? const <FontFeature>[FontFeature.tabularFigures()]
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
