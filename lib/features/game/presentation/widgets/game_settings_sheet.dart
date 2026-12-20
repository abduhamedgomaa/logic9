import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../application/game/game_controller.dart';
import '../../../../application/game/game_state.dart';
import '../../../../domain/sudoku/difficulty.dart';
import '../../../../shared/sound/app_sounds.dart';
import '../../../../shared/widgets/soft_pressable.dart';
import '../../../start/presentation/difficulty_selector.dart';
import '../game_strings.dart';
import 'logic9_mark.dart';

/// Bottom sheet with difficulty selection, pause/resume, and a new game.
///
/// Starting a game is routed through [onStartNewGame] so the root presentation
/// phase can move to the loading screen; the sheet never starts generation.
class GameSettingsSheet extends StatefulWidget {
  const GameSettingsSheet({
    super.key,
    required this.controller,
    required this.initialDifficulty,
    required this.onStartNewGame,
  });

  final GameController controller;
  final DifficultyLevel initialDifficulty;
  final ValueChanged<DifficultyLevel> onStartNewGame;

  @override
  State<GameSettingsSheet> createState() => _GameSettingsSheetState();
}

class _GameSettingsSheetState extends State<GameSettingsSheet> {
  late DifficultyLevel _difficulty = widget.initialDifficulty;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerState);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerState);
    super.dispose();
  }

  void _onControllerState(GameState _) {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _startNewGame() async {
    final controller = widget.controller;
    final state = controller.state;
    final needsConfirmation =
        state.session != null &&
        state.status != GameStatus.idle &&
        state.status != GameStatus.completed &&
        state.status != GameStatus.generating;

    if (needsConfirmation) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text(GameStrings.newGameConfirmTitle),
            content: const Text(GameStrings.newGameConfirmMessage),
            actions: <Widget>[
              TextButton(
                onPressed: () {
                  AppSounds.instance.playPress();
                  Navigator.of(dialogContext).pop(false);
                },
                child: const Text(GameStrings.cancel),
              ),
              FilledButton(
                key: const Key('confirm-new-game'),
                onPressed: () {
                  AppSounds.instance.playPress();
                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text(GameStrings.confirmStart),
              ),
            ],
          );
        },
      );
      if (!mounted || confirmed != true) {
        return;
      }
    }

    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
    widget.onStartNewGame(_difficulty);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final isGenerating = state.status == GameStatus.generating;
    final canPause = state.status == GameStatus.ready;
    final canResume = state.status == GameStatus.paused;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      key: const Key('settings-sheet'),
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.secondaryText.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      GameStrings.settings,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  SoftPressable(
                    key: const Key('settings-close'),
                    onTap: () => Navigator.of(context).pop(),
                    semanticLabel: GameStrings.close,
                    radius: 10,
                    padding: const EdgeInsets.all(7),
                    backgroundColor: AppColors.surface,
                    borderColor: AppColors.cellBorder,
                    child: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.primaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(GameStrings.difficultySection, style: textTheme.titleSmall),
              const SizedBox(height: 10),
              DifficultySelector(
                selected: _difficulty,
                enabled: !isGenerating,
                onChanged: (level) => setState(() => _difficulty = level),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                key: const Key('settings-pause-toggle'),
                onPressed: isGenerating || (!canPause && !canResume)
                    ? null
                    : () {
                        AppSounds.instance.playPress();
                        if (canPause) {
                          widget.controller.pause();
                        } else {
                          widget.controller.resume();
                        }
                      },
                icon: Icon(
                  canResume ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  size: 18,
                ),
                label: Text(canResume ? GameStrings.resume : GameStrings.pause),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: AppColors.primaryText,
                  side: const BorderSide(color: AppColors.cellBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: textTheme.labelLarge,
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('new-game-button'),
                onPressed: isGenerating
                    ? null
                    : () {
                        AppSounds.instance.playPress();
                        _startNewGame();
                      },
                child: const Text(GameStrings.newGame),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Logic9Mark(size: 16),
                  const SizedBox(width: 6),
                  Text(
                    GameStrings.gameName,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
