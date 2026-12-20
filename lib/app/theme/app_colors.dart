import 'package:flutter/material.dart';

/// Soft Sage & Lavender palette used across the game UI.
///
/// The seven base colours are fixed. The remaining values are quiet tints and
/// derived tones used for borders, states, and text on light surfaces.
abstract final class AppColors {
  // Base palette.
  static const Color background = Color(0xFFFAF7F0);
  static const Color sage = Color(0xFFE8F0E9);
  static const Color lavender = Color(0xFFE9E8F8);
  static const Color skyBlue = Color(0xFFDCE9F7);
  static const Color blush = Color(0xFFF5E5E3);
  static const Color primaryText = Color(0xFF344D70);
  static const Color secondaryText = Color(0xFF7B8494);

  // Surfaces.
  static const Color surface = Color(0xFFFFFDF9);
  static const Color boardSurface = Color(0xFFFFFEFC);

  // Board lines.
  static const Color cellBorder = Color(0xFFEBE7DE);
  static const Color boxBorder = Color(0xFFB9C7D6);
  static const Color boardBorder = Color(0xFF93A7BC);

  // Board state tints.
  static const Color peerTint = Color(0xFFF4F8F3);
  static const Color sameDigitTint = Color(0xFFF1F0FA);
  static const Color errorTint = Color(0xFFFAEEEC);
  static const Color hintTint = Color(0xFFEDEBFA);

  // Text and feedback.
  static const Color playerText = Color(0xFF4F7360);
  static const Color error = Color(0xFFC1746A);
  static const Color success = Color(0xFF5C8169);

  // Shadows and overlays.
  static const Color shadow = Color(0x12344D70);
  static const Color scrim = Color(0x66FAF7F0);
}
