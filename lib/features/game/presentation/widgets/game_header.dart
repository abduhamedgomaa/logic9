import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/soft_pressable.dart';
import '../game_strings.dart';
import 'logic9_mark.dart';

/// Compact top bar with back, identity, and settings.
class GameHeader extends StatelessWidget {
  const GameHeader({
    super.key,
    required this.onBackPressed,
    required this.onSettingsPressed,
  });

  final VoidCallback onBackPressed;
  final VoidCallback onSettingsPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: <Widget>[
        SoftPressable(
          key: const Key('back-button'),
          onTap: onBackPressed,
          semanticLabel: GameStrings.back,
          radius: 10,
          padding: const EdgeInsets.all(8),
          backgroundColor: AppColors.surface,
          borderColor: AppColors.cellBorder,
          child: const Icon(
            Icons.arrow_back_rounded,
            size: 18,
            color: AppColors.primaryText,
          ),
        ),
        const SizedBox(width: 8),
        const Logic9Mark(size: 30),
        const SizedBox(width: 8),
        Expanded(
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
                      Text(
                        GameStrings.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                      Text(
                        GameStrings.gameName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        SoftPressable(
          key: const Key('settings-button'),
          onTap: onSettingsPressed,
          semanticLabel: GameStrings.settings,
          radius: 10,
          padding: const EdgeInsets.all(8),
          backgroundColor: AppColors.surface,
          borderColor: AppColors.cellBorder,
          child: const Icon(
            Icons.settings_outlined,
            size: 18,
            color: AppColors.primaryText,
          ),
        ),
      ],
    );
  }
}
