import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/sound/app_sounds.dart';
import '../../../../shared/widgets/soft_card.dart';
import '../game_strings.dart';

/// Soft pause veil shown on return to the app and from the settings sheet.
class PausedOverlay extends StatelessWidget {
  const PausedOverlay({super.key, required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      key: const Key('pause-overlay'),
      color: AppColors.scrim.withValues(alpha: 0.62),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        radius: 14,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.sage,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.pause_rounded,
                size: 20,
                color: AppColors.playerText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              GameStrings.pausedTitle,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              GameStrings.pausedMessage,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            FilledButton(
              key: const Key('resume-button'),
              onPressed: AppSounds.pressed(onResume),
              child: const Text(GameStrings.resume),
            ),
          ],
        ),
      ),
    );
  }
}
