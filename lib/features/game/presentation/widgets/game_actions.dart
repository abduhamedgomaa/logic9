import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/soft_pressable.dart';
import '../game_strings.dart';

/// Undo, redo, and clear controls.
///
/// The buttons only forward taps; availability comes from [GameState] through
/// the flags passed by the screen.
class GameActions extends StatelessWidget {
  const GameActions({
    super.key,
    required this.canUndo,
    required this.canRedo,
    required this.canClear,
    required this.onUndo,
    required this.onRedo,
    required this.onClear,
    this.height = 44,
  });

  final bool canUndo;
  final bool canRedo;
  final bool canClear;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onClear;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _ActionButton(
            buttonKey: const Key('action-undo'),
            icon: Icons.undo_rounded,
            label: GameStrings.undo,
            enabled: canUndo,
            onTap: onUndo,
            height: height,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _ActionButton(
            buttonKey: const Key('action-redo'),
            icon: Icons.redo_rounded,
            label: GameStrings.redo,
            enabled: canRedo,
            onTap: onRedo,
            height: height,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _ActionButton(
            buttonKey: const Key('action-clear'),
            icon: Icons.backspace_outlined,
            label: GameStrings.clear,
            enabled: canClear,
            onTap: onClear,
            height: height,
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    required this.height,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? AppColors.playerText : AppColors.secondaryText;

    return SizedBox(
      height: height,
      child: SoftPressable(
        key: buttonKey,
        onTap: enabled ? onTap : null,
        semanticLabel: label,
        radius: 12,
        backgroundColor: enabled
            ? AppColors.surface
            : AppColors.background.withValues(alpha: 0.6),
        borderColor: AppColors.cellBorder,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 16,
              color: color.withValues(alpha: enabled ? 1 : 0.55),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color.withValues(alpha: enabled ? 1 : 0.6),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
