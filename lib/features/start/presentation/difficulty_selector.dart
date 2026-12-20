import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../domain/sudoku/difficulty.dart';
import '../../../shared/widgets/soft_pressable.dart';
import '../../game/presentation/game_formatters.dart';

/// Four rectangular difficulty choices used by the start screen and settings.
class DifficultySelector extends StatelessWidget {
  const DifficultySelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final DifficultyLevel selected;
  final ValueChanged<DifficultyLevel> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 480 ? 4 : 2;
        const levels = DifficultyLevel.values;
        final rows = <List<DifficultyLevel>>[];
        for (var index = 0; index < levels.length; index += columns) {
          final end = (index + columns).clamp(0, levels.length).toInt();
          rows.add(levels.sublist(index, end));
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (
              var rowIndex = 0;
              rowIndex < rows.length;
              rowIndex++
            ) ...<Widget>[
              if (rowIndex > 0) const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  for (
                    var index = 0;
                    index < rows[rowIndex].length;
                    index++
                  ) ...<Widget>[
                    if (index > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _DifficultyChoice(
                        level: rows[rowIndex][index],
                        selected: rows[rowIndex][index] == selected,
                        enabled: enabled,
                        onTap: () => onChanged(rows[rowIndex][index]),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _DifficultyChoice extends StatelessWidget {
  const _DifficultyChoice({
    required this.level,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final DifficultyLevel level;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = difficultyLabel(level);
    final color = selected ? AppColors.primaryText : AppColors.secondaryText;

    return SoftPressable(
      key: Key('difficulty-${level.name}'),
      onTap: enabled ? onTap : null,
      semanticLabel: label,
      radius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      backgroundColor: selected ? AppColors.lavender : AppColors.surface,
      borderColor: selected
          ? AppColors.primaryText.withValues(alpha: 0.28)
          : AppColors.cellBorder,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
