import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../application/game/game_state.dart';
import '../../../../shared/sound/app_sounds.dart';
import '../../../../shared/widgets/soft_card.dart';
import '../../../game/presentation/game_formatters.dart';
import '../../../game/presentation/game_strings.dart';

/// Inline generation failure message. It lives inside the difficulty card so
/// showing it never pushes the level choices off screen.
class StartErrorStrip extends StatelessWidget {
  const StartErrorStrip({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final GameGenerationError error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SoftCard(
      color: AppColors.blush.withValues(alpha: 0.72),
      borderColor: AppColors.blush,
      radius: 12,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
      shadows: const <BoxShadow>[],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                    width: 260,
                    child: Text(
                      '${generationErrorMessage(error)} ${GameStrings.retryHint}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primaryText,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const Key('retry-button'),
              onPressed: AppSounds.pressed(onRetry),
              child: const Text(GameStrings.retry),
            ),
          ),
        ],
      ),
    );
  }
}
