import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/sound/app_sounds.dart';
import '../../../../shared/widgets/soft_pressable.dart';

/// Latin digit pad with digits 1–9 only.
///
/// The pad is always laid out left-to-right, matching the board. Clear lives
/// with the other actions so the play screen keeps one predictable order.
class NumberPad extends StatelessWidget {
  const NumberPad({
    super.key,
    required this.enabled,
    required this.onDigit,
    this.rowHeight = 44,
  });

  final bool enabled;
  final ValueChanged<int> onDigit;
  final double rowHeight;

  static const double _gap = 6;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 520;
        final digits = <Widget>[
          for (var digit = 1; digit <= 9; digit++)
            _DigitButton(
              digit: digit,
              enabled: enabled,
              onTap: () => onDigit(digit),
            ),
        ];
        final rows = wide
            ? <List<Widget>>[digits]
            : <List<Widget>>[digits.sublist(0, 5), digits.sublist(5)];

        return Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (
                var rowIndex = 0;
                rowIndex < rows.length;
                rowIndex++
              ) ...<Widget>[
                if (rowIndex > 0) const SizedBox(height: _gap),
                Row(
                  children: <Widget>[
                    for (
                      var index = 0;
                      index < rows[rowIndex].length;
                      index++
                    ) ...<Widget>[
                      if (index > 0) const SizedBox(width: _gap),
                      Expanded(
                        child: SizedBox(
                          height: rowHeight,
                          child: rows[rowIndex][index],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DigitButton extends StatelessWidget {
  const _DigitButton({
    required this.digit,
    required this.enabled,
    required this.onTap,
  });

  final int digit;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? AppColors.primaryText : AppColors.secondaryText;
    return SoftPressable(
      key: Key('pad-$digit'),
      onTap: enabled ? onTap : null,
      semanticLabel: '$digit',
      radius: 12,
      backgroundColor: enabled
          ? AppColors.surface
          : AppColors.background.withValues(alpha: 0.6),
      borderColor: AppColors.cellBorder,
      playSound: () => AppSounds.instance.playInput(),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$digit',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: color.withValues(alpha: enabled ? 1 : 0.55),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
