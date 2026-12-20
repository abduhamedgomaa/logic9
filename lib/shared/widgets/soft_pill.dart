import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// A compact rounded-rectangle label used for secondary metadata.
class SoftPill extends StatelessWidget {
  const SoftPill({
    super.key,
    required this.label,
    this.color = AppColors.sage,
    this.foregroundColor = AppColors.primaryText,
  });

  final String label;
  final Color color;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foregroundColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
