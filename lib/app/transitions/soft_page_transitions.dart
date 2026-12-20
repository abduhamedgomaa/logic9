import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// A quiet fade-and-slide `AnimatedSwitcher` for the four presentation phases.
///
/// The child is keyed by the phase name, so a phase change is the only thing
/// that starts a transition. Reducing motion removes both duration and slide.
class SoftPageSwitcher extends StatelessWidget {
  const SoftPageSwitcher({
    super.key,
    required this.pageKey,
    required this.child,
  });

  final String pageKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    final duration = AppMotion.effective(context, AppMotion.reveal);
    final begin = reduceMotion ? Offset.zero : const Offset(0, 0.012);

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.curveFor(context),
      switchOutCurve: AppMotion.curveFor(context),
      transitionBuilder: (widget, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: begin,
              end: Offset.zero,
            ).animate(animation),
            child: widget,
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey<String>(pageKey), child: child),
    );
  }
}
