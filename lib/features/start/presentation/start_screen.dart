import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_motion.dart';
import '../../../application/game/game_state.dart';
import '../../../domain/sudoku/difficulty.dart';
import 'widgets/start_difficulty_panel.dart';
import 'widgets/start_hero.dart';

/// Entry screen: choose a level, then start generation explicitly.
///
/// The background is plain Cream with one tiny corner motif — no repeated
/// Sudoku watermark. Nothing scrolls; every size comes from the real space
/// reported by [LayoutBuilder].
class StartScreen extends StatefulWidget {
  const StartScreen({
    super.key,
    required this.initialDifficulty,
    this.generationError,
    required this.onStart,
    required this.onRetry,
  });

  final DifficultyLevel initialDifficulty;
  final GameGenerationError? generationError;
  final ValueChanged<DifficultyLevel> onStart;
  final VoidCallback onRetry;

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late DifficultyLevel _difficulty = widget.initialDifficulty;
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
  void didUpdateWidget(StartScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDifficulty != widget.initialDifficulty) {
      setState(() => _difficulty = widget.initialDifficulty);
    }
  }

  void _changeDifficulty(DifficultyLevel level) {
    setState(() => _difficulty = level);
  }

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.effective(context, AppMotion.reveal);
    final curve = AppMotion.curveFor(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: <Widget>[
          const Positioned(
            top: 8,
            right: 10,
            child: IgnorePointer(
              child: SizedBox(
                width: 72,
                height: 72,
                child: CustomPaint(
                  key: Key('start-corner-motif'),
                  painter: _StartCornerMotif(),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact =
                    constraints.maxHeight < 640 || constraints.maxWidth < 360;
                final landscape =
                    constraints.maxWidth >= 640 &&
                    constraints.maxWidth > constraints.maxHeight * 1.5;
                final maxWidth = landscape ? 860.0 : (compact ? 360.0 : 420.0);

                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 12 : 24,
                        vertical: compact ? 6 : 16,
                      ),
                      child: AnimatedOpacity(
                        opacity: _revealed ? 1 : 0,
                        duration: duration,
                        curve: curve,
                        child: landscape
                            ? _buildLandscape()
                            : _buildPortrait(compact),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortrait(bool compact) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: StartHero(compact: compact),
          ),
        ),
        SizedBox(height: compact ? 6 : 10),
        _buildPanel(compact: compact),
      ],
    );
  }

  Widget _buildLandscape() {
    return Row(
      textDirection: TextDirection.rtl,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        const SizedBox(
          width: 116,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: StartHero(compact: true),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: _buildPanel(compact: true)),
      ],
    );
  }

  Widget _buildPanel({required bool compact}) {
    return StartDifficultyPanel(
      selected: _difficulty,
      onChanged: _changeDifficulty,
      onStart: () => widget.onStart(_difficulty),
      onRetry: widget.onRetry,
      generationError: widget.generationError,
      compact: compact,
    );
  }
}

/// One quiet 3×3 corner detail. It is intentionally small and never repeated
/// across the screen — the old full-screen watermark was removed entirely.
class _StartCornerMotif extends CustomPainter {
  const _StartCornerMotif();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primaryText.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (var index = 1; index < 3; index++) {
      final offset = size.width * index / 3;
      canvas.drawLine(Offset(offset, 0), Offset(offset, size.height), paint);
      canvas.drawLine(Offset(0, offset), Offset(size.width, offset), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StartCornerMotif oldDelegate) => false;
}
