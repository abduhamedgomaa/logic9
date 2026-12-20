import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../application/game/game_state.dart';
import '../../../../shared/sound/app_sounds.dart';
import '../game_formatters.dart';
import '../game_strings.dart';
import '../game_view_data.dart';

/// One-line feedback: an inline retry for generation errors, otherwise a quiet
/// status message. It never scrolls or changes the fixed play layout.
class GameFeedbackLine extends StatelessWidget {
  const GameFeedbackLine({
    super.key,
    required this.state,
    required this.message,
    required this.onRetry,
  });

  final GameState state;
  final GameMessage message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final error = state.lastGenerationError;
    if (error != null &&
        state.status != GameStatus.paused &&
        state.status != GameStatus.generating) {
      return SizedBox(
        height: 32,
        child: Row(
          children: <Widget>[
            const Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: AppColors.error,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                generationErrorMessage(error),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.error,
                  height: 1.2,
                ),
              ),
            ),
            TextButton(
              key: const Key('retry-button'),
              onPressed: AppSounds.pressed(onRetry),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(GameStrings.retry),
              ),
            ),
          ],
        ),
      );
    }

    final color = switch (message.tone) {
      GameMessageTone.neutral => AppColors.secondaryText,
      GameMessageTone.accent => AppColors.playerText,
      GameMessageTone.success => AppColors.success,
      GameMessageTone.error => AppColors.error,
    };

    return Semantics(
      liveRegion: true,
      child: SizedBox(
        height: 26,
        child: Center(
          child: AnimatedSwitcher(
            duration: AppMotion.effective(context, AppMotion.fast),
            switchInCurve: AppMotion.curveFor(context),
            switchOutCurve: AppMotion.curveFor(context),
            child: Text(
              message.text,
              key: ValueKey<String>(message.text),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: color, height: 1.2),
            ),
          ),
        ),
      ),
    );
  }
}
