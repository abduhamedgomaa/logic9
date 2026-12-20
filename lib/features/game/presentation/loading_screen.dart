import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../domain/sudoku/difficulty.dart';
import '../../../shared/sound/app_sounds.dart';
import '../../../shared/widgets/soft_backdrop.dart';
import '../../../shared/widgets/soft_card.dart';
import 'game_formatters.dart';
import 'game_strings.dart';

/// Dedicated generation screen with a calm progress indicator.
///
/// Cancellation is offered only when a previous session can be restored.
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({
    super.key,
    required this.difficulty,
    required this.canCancel,
    required this.onCancel,
  });

  final DifficultyLevel difficulty;
  final bool canCancel;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Stack(
        children: <Widget>[
          const Positioned.fill(child: SoftBackdrop()),
          SafeArea(
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxWidth = constraints.maxWidth < 360
                      ? constraints.maxWidth - 24
                      : 360.0;
                  return ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: SoftCard(
                      radius: 14,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const SizedBox(
                              key: Key('loading-progress'),
                              width: 30,
                              height: 30,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.6,
                                color: AppColors.primaryText,
                              ),
                            ),
                            const SizedBox(height: 14),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                GameStrings.generating,
                                textAlign: TextAlign.center,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                difficultyLabel(difficulty),
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ),
                            if (canCancel)
                              TextButton(
                                key: const Key('cancel-generation-button'),
                                onPressed: AppSounds.pressed(onCancel),
                                child: const Text(GameStrings.cancel),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
