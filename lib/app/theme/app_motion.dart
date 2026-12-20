import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Shared motion values for the game UI.
///
/// Durations stay in the 150–250 ms range so transitions feel calm. Every
/// helper honours the platform "Reduce Motion" accessibility setting.
abstract final class AppMotion {
  static const Duration press = Duration(milliseconds: 150);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration reveal = Duration(milliseconds: 240);
  static const Duration flash = Duration(milliseconds: 240);
  static const Duration hintHighlight = Duration(milliseconds: 1200);
  static const Curve curve = Curves.easeInOutCubic;

  /// Whether the platform asks the app to avoid animations.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }

  /// [base] when animations are allowed, otherwise [Duration.zero].
  static Duration effective(BuildContext context, Duration base) {
    return reduceMotion(context) ? Duration.zero : base;
  }

  /// The shared [curve], or [Curves.linear] when motion is reduced.
  static Curve curveFor(BuildContext context) {
    return reduceMotion(context) ? Curves.linear : curve;
  }
}

/// Reusable soft shadows used by cards and floating surfaces.
abstract final class AppShadows {
  static const List<BoxShadow> soft = <BoxShadow>[
    BoxShadow(color: AppColors.shadow, blurRadius: 12, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> raised = <BoxShadow>[
    BoxShadow(color: AppColors.shadow, blurRadius: 18, offset: Offset(0, 8)),
  ];
}
