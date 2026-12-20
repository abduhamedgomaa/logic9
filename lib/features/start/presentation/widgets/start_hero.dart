import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../game/presentation/game_strings.dart';
import '../../../game/presentation/widgets/logic9_mark.dart';

/// Compact brand header: the existing Logic9 mark, a strong wordmark, and a
/// single calm tagline. No large illustration and no wasted space above it.
class StartHero extends StatelessWidget {
  const StartHero({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Logic9Mark(size: compact ? 36 : 46),
        SizedBox(height: compact ? 6 : 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            GameStrings.appName,
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ),
        SizedBox(height: compact ? 2 : 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                GameStrings.gameName,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.primaryText,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '•',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                GameStrings.startTagline,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
