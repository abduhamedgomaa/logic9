import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_motion.dart';
import '../../../domain/sudoku/difficulty.dart';
import '../../../shared/sound/app_sounds.dart';
import '../../../shared/widgets/soft_backdrop.dart';
import '../../../shared/widgets/soft_card.dart';
import 'game_formatters.dart';
import 'game_strings.dart';
import 'widgets/logic9_mark.dart';

/// Calm completion screen shown after the final unit flash has finished.
class WinScreen extends StatefulWidget {
  const WinScreen({
    super.key,
    required this.difficulty,
    required this.elapsed,
    required this.hintsUsed,
    required this.onNewPuzzle,
    required this.onChooseDifficulty,
  });

  final DifficultyLevel difficulty;
  final Duration elapsed;
  final int hintsUsed;
  final VoidCallback onNewPuzzle;
  final VoidCallback onChooseDifficulty;

  @override
  State<WinScreen> createState() => _WinScreenState();
}

class _WinScreenState extends State<WinScreen> {
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _revealed = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final duration = AppMotion.effective(context, AppMotion.reveal);
    final curve = AppMotion.curveFor(context);
    final offset = AppMotion.reduceMotion(context)
        ? Offset.zero
        : const Offset(0, 0.018);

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
                      : 380.0;
                  return ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: AnimatedSlide(
                      offset: _revealed ? Offset.zero : offset,
                      duration: duration,
                      curve: curve,
                      child: AnimatedOpacity(
                        opacity: _revealed ? 1 : 0,
                        duration: duration,
                        curve: curve,
                        child: SoftCard(
                          radius: 16,
                          padding: constraints.maxHeight < 620
                              ? const EdgeInsets.fromLTRB(18, 16, 18, 10)
                              : const EdgeInsets.fromLTRB(24, 24, 24, 16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              const Center(child: Logic9Mark(size: 48)),
                              const SizedBox(height: 12),
                              Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    GameStrings.winTitle,
                                    key: const Key('win-title'),
                                    style: textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                GameStrings.winMessage,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.secondaryText,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _StatTile(
                                      icon: Icons.schedule_rounded,
                                      label: GameStrings.time,
                                      value: formatElapsed(widget.elapsed),
                                      valueKey: const Key('win-time'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _StatTile(
                                      icon: Icons.lightbulb_outline_rounded,
                                      label: GameStrings.hintsUsed,
                                      value: '${widget.hintsUsed}',
                                      valueKey: const Key('win-hints'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              FilledButton(
                                key: const Key('new-puzzle-button'),
                                onPressed: AppSounds.pressed(
                                  widget.onNewPuzzle,
                                ),
                                child: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(GameStrings.newPuzzle),
                                ),
                              ),
                              const SizedBox(height: 4),
                              TextButton(
                                key: const Key('choose-difficulty-button'),
                                onPressed: AppSounds.pressed(
                                  widget.onChooseDifficulty,
                                ),
                                child: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(GameStrings.chooseDifficulty),
                                ),
                              ),
                            ],
                          ),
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

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueKey,
  });

  final IconData icon;
  final String label;
  final String value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 13, color: AppColors.secondaryText),
              const SizedBox(width: 4),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            key: valueKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
