import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../application/game/game_state.dart';
import '../../../../shared/sound/app_sounds.dart';
import '../../../../shared/widgets/soft_card.dart';
import '../../../../shared/widgets/soft_pill.dart';
import '../game_formatters.dart';
import '../game_strings.dart';
import '../game_view_data.dart';

/// The small status and feedback area below the controls.
class GameStatusArea extends StatelessWidget {
  const GameStatusArea({
    super.key,
    required this.state,
    required this.message,
    required this.onRetry,
    required this.onNewGame,
    required this.onStartGame,
  });

  final GameState state;
  final GameMessage message;
  final VoidCallback onRetry;
  final VoidCallback onNewGame;
  final VoidCallback onStartGame;

  @override
  Widget build(BuildContext context) {
    if (state.status == GameStatus.completed) {
      return _CompletionCard(session: state.session, onNewGame: onNewGame);
    }

    final error = state.lastGenerationError;
    if (error != null &&
        state.status != GameStatus.paused &&
        state.status != GameStatus.generating) {
      return _ErrorCard(error: error, onRetry: onRetry);
    }

    if (state.status == GameStatus.idle && state.session == null) {
      return _IdleCard(onStartGame: onStartGame);
    }

    return _MessageLine(message: message);
  }
}

class _MessageLine extends StatelessWidget {
  const _MessageLine({required this.message});

  final GameMessage message;

  @override
  Widget build(BuildContext context) {
    final color = switch (message.tone) {
      GameMessageTone.neutral => AppColors.secondaryText,
      GameMessageTone.accent => AppColors.playerText,
      GameMessageTone.success => AppColors.success,
      GameMessageTone.error => AppColors.error,
    };

    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
            ).textTheme.bodyMedium?.copyWith(color: color, height: 1.5),
          ),
        ),
      ),
    );
  }
}

class _CompletionCard extends StatelessWidget {
  const _CompletionCard({required this.session, required this.onNewGame});

  final GameSession? session;
  final VoidCallback onNewGame;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stats = session;
    final elapsed = stats?.elapsed ?? Duration.zero;

    return SoftCard(
      color: AppColors.lavender.withValues(alpha: 0.65),
      borderColor: AppColors.lavender,
      shadows: const <BoxShadow>[],
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.sage,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 19,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  GameStrings.completedTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              SoftPill(
                label: '${GameStrings.time} ${formatElapsed(elapsed)}',
                color: AppColors.surface,
              ),
              SoftPill(
                label: '${GameStrings.mistakes} ${stats?.mistakes ?? 0}',
                color: AppColors.surface,
              ),
              SoftPill(
                label: '${GameStrings.hintsUsed} ${stats?.hintsUsed ?? 0}',
                color: AppColors.surface,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: const Key('completion-new-game'),
              onPressed: AppSounds.pressed(onNewGame),
              child: const Text(GameStrings.newGame),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error, required this.onRetry});

  final GameGenerationError error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SoftCard(
      color: AppColors.blush.withValues(alpha: 0.7),
      borderColor: AppColors.blush,
      shadows: const <BoxShadow>[],
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  generationErrorMessage(error),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.primaryText,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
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

class _IdleCard extends StatelessWidget {
  const _IdleCard({required this.onStartGame});

  final VoidCallback onStartGame;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      color: AppColors.sage.withValues(alpha: 0.6),
      borderColor: AppColors.sage,
      shadows: const <BoxShadow>[],
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            GameStrings.noGame,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.primaryText,
              height: 1.5,
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: const Key('start-game-button'),
              onPressed: AppSounds.pressed(onStartGame),
              child: const Text(GameStrings.startGame),
            ),
          ),
        ],
      ),
    );
  }
}
