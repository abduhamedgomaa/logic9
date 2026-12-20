import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// The calm Sage → background → Lavender gradient used by every screen.
class SoftBackdrop extends StatelessWidget {
  const SoftBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[
            AppColors.sage,
            AppColors.background,
            AppColors.lavender,
          ],
          stops: <double>[0, 0.52, 1],
        ),
      ),
    );
  }
}
