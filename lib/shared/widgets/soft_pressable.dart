import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../sound/app_sounds.dart';

/// A softly rounded tappable surface with a subtle press scale.
///
/// The widget never runs game logic; callers decide what [onTap] means.
class SoftPressable extends StatefulWidget {
  const SoftPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.backgroundColor = AppColors.surface,
    this.borderColor,
    this.radius = 12,
    this.padding = EdgeInsets.zero,
    this.pressScale = 0.97,
    this.shadows = const <BoxShadow>[],
    this.playSound,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final Color backgroundColor;
  final Color? borderColor;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double pressScale;
  final List<BoxShadow> shadows;

  /// Sound to play on tap. Defaults to the standard UI press sound.
  final VoidCallback? playSound;

  @override
  State<SoftPressable> createState() => _SoftPressableState();
}

class _SoftPressableState extends State<SoftPressable> {
  bool _pressed = false;

  bool get _interactive => widget.onTap != null || widget.onLongPress != null;

  void _setPressed(bool value) {
    if (!_interactive || _pressed == value) {
      return;
    }
    setState(() => _pressed = value);
  }

  void _handleTap() {
    (widget.playSound ?? AppSounds.instance.playPress)();
    widget.onTap?.call();
  }

  void _handleLongPress() {
    (widget.playSound ?? AppSounds.instance.playPress)();
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(widget.radius);

    return Semantics(
      button: true,
      enabled: _interactive,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _pressed ? widget.pressScale : 1,
        duration: AppMotion.effective(context, AppMotion.press),
        curve: AppMotion.curveFor(context),
        child: Container(
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            borderRadius: borderRadius,
            border: widget.borderColor == null
                ? null
                : Border.all(color: widget.borderColor!),
            boxShadow: widget.shadows,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap == null ? null : _handleTap,
              onLongPress: widget.onLongPress == null ? null : _handleLongPress,
              onTapDown: (_) => _setPressed(true),
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
