import 'package:flutter/material.dart';

import 'package:logic9/application/game/game_timer.dart';
import 'package:logic9/application/generation/puzzle_generation_service.dart';

import 'game_root.dart';
import 'theme/app_theme.dart';

class Logic9App extends StatelessWidget {
  const Logic9App({super.key, this.generationService, this.timer});

  /// Optional test seams forwarded to [GameRoot].
  final PuzzleGenerationService? generationService;
  final GameTimer? timer;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Logic9',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: GameRoot(generationService: generationService, timer: timer),
    );
  }
}
