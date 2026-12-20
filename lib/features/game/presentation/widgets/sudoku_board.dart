import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../domain/sudoku/board_geometry.dart';
import '../game_view_data.dart';
import 'sudoku_cell.dart';

/// LTR 9×9 board presentation.
///
/// The board is always laid out left-to-right, even inside the Arabic RTL
/// shell, so row and column geometry stay stable.
class SudokuBoardView extends StatelessWidget {
  const SudokuBoardView({
    super.key,
    required this.view,
    required this.onCellTap,
    this.flashRevision = 0,
  });

  /// Shared by the surface, the frame, and the grid inset.
  static const double frameRadius = 12;
  static const double frameWidth = 1.5;

  final GameViewData view;
  final ValueChanged<int>? onCellTap;
  final int flashRevision;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        key: const Key('sudoku-board-frame'),
        // The cells used to sit flush against a rectangular inset, covering
        // the curved parts of a background border. Inset the grid by the
        // stroke width so the geometry is unchanged.
        padding: const EdgeInsets.all(frameWidth),
        decoration: BoxDecoration(
          color: AppColors.boardSurface,
          borderRadius: BorderRadius.circular(frameRadius),
          boxShadow: AppShadows.soft,
        ),
        // Painted after the grid: the frame can never be occluded by the
        // opaque cells at the rounded corners.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(frameRadius),
          border: Border.all(color: AppColors.boardBorder, width: frameWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: Directionality(
          key: const Key('board-directionality'),
          textDirection: TextDirection.ltr,
          child: Column(
            children: <Widget>[
              for (var row = 0; row < BoardGeometry.size; row++)
                Expanded(
                  child: Row(
                    children: <Widget>[
                      for (
                        var column = 0;
                        column < BoardGeometry.size;
                        column++
                      )
                        Expanded(
                          child: SudokuCellView(
                            cell: view.cellAt(
                              BoardGeometry.indexOf(row, column),
                            ),
                            flashRevision: flashRevision,
                            onTap: onCellTap == null
                                ? null
                                : () => onCellTap!(
                                    BoardGeometry.indexOf(row, column),
                                  ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
