import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../domain/sudoku/board_geometry.dart';
import '../../../../shared/sound/app_sounds.dart';
import '../game_view_data.dart';

/// One cell of the 9×9 grid.
class SudokuCellView extends StatelessWidget {
  const SudokuCellView({
    super.key,
    required this.cell,
    required this.onTap,
    this.flashRevision = 0,
  });

  final CellViewData cell;
  final VoidCallback? onTap;
  final int flashRevision;

  @override
  Widget build(BuildContext context) {
    final row = BoardGeometry.rowOf(cell.index);
    final column = BoardGeometry.columnOf(cell.index);

    return Semantics(
      key: ValueKey<String>('cell-${cell.index}'),
      button: true,
      selected: cell.isSelected,
      label: _semanticLabel(row, column),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                AppSounds.instance.playInput();
                onTap!();
              },
        child: AnimatedContainer(
          duration: AppMotion.effective(context, AppMotion.standard),
          curve: AppMotion.curveFor(context),
          decoration: BoxDecoration(
            color: _backgroundColor(cell.background),
            border: _borderFor(row, column),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedSwitcher(
                        duration: AppMotion.effective(context, AppMotion.flash),
                        switchInCurve: AppMotion.curveFor(context),
                        switchOutCurve: AppMotion.curveFor(context),
                        transitionBuilder: (widget, animation) =>
                            FadeTransition(opacity: animation, child: widget),
                        child: cell.isFlashing
                            ? KeyedSubtree(
                                key: ValueKey<String>(
                                  'flash-${cell.index}-$flashRevision',
                                ),
                                child: Container(
                                  key: Key('flash-cell-${cell.index}'),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withValues(
                                      alpha: 0.18,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              )
                            : SizedBox(
                                key: ValueKey<String>('no-flash-${cell.index}'),
                              ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(constraints.maxWidth * 0.08),
                    child: _buildContent(context, constraints.maxWidth),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedSwitcher(
                        duration: AppMotion.effective(context, AppMotion.fast),
                        switchInCurve: AppMotion.curveFor(context),
                        switchOutCurve: AppMotion.curveFor(context),
                        transitionBuilder: (widget, animation) =>
                            FadeTransition(opacity: animation, child: widget),
                        child: cell.isHinted
                            ? Container(
                                key: Key('hint-cell-${cell.index}'),
                                margin: const EdgeInsets.all(1.5),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.lavender,
                                    width: 1.5,
                                  ),
                                ),
                              )
                            : SizedBox(
                                key: ValueKey<String>('no-hint-${cell.index}'),
                              ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, double cellWidth) {
    if (cell.value == 0) {
      return const SizedBox.shrink();
    }

    return AnimatedSwitcher(
      duration: AppMotion.effective(context, AppMotion.fast),
      switchInCurve: AppMotion.curveFor(context),
      switchOutCurve: AppMotion.curveFor(context),
      transitionBuilder: (widget, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
            child: widget,
          ),
        );
      },
      child: FittedBox(
        key: ValueKey<String>('value-${cell.value}-${cell.isGiven}'),
        fit: BoxFit.scaleDown,
        child: Text(
          '${cell.value}',
          style: TextStyle(
            fontSize: cellWidth * 0.52,
            height: 1,
            fontWeight: cell.isGiven ? FontWeight.w700 : FontWeight.w600,
            color: cell.isError
                ? AppColors.error
                : cell.isGiven
                ? AppColors.primaryText
                : AppColors.playerText,
          ),
        ),
      ),
    );
  }

  String _semanticLabel(int row, int column) {
    final value = cell.value == 0 ? 'فارغة' : 'الرقم ${cell.value}';
    final state = cell.isError
        ? '، خطأ'
        : cell.isGiven
        ? '، خلية أصلية'
        : cell.isHinted
        ? '، تلميح'
        : '';
    return 'صف ${row + 1}، عمود ${column + 1}، $value$state';
  }

  static Color _backgroundColor(CellBackground background) {
    return switch (background) {
      CellBackground.selected => AppColors.skyBlue,
      CellBackground.hinted => AppColors.hintTint,
      CellBackground.error => AppColors.errorTint,
      CellBackground.sameDigit => AppColors.sameDigitTint,
      CellBackground.peer => AppColors.peerTint,
      CellBackground.none => AppColors.boardSurface,
    };
  }

  static Border _borderFor(int row, int column) {
    final rightHeavy = column == 2 || column == 5;
    final bottomHeavy = row == 2 || row == 5;

    return Border(
      right: column == BoardGeometry.size - 1
          ? BorderSide.none
          : BorderSide(
              color: rightHeavy ? AppColors.boxBorder : AppColors.cellBorder,
              width: rightHeavy ? 1.4 : 0.7,
            ),
      bottom: row == BoardGeometry.size - 1
          ? BorderSide.none
          : BorderSide(
              color: bottomHeavy ? AppColors.boxBorder : AppColors.cellBorder,
              width: bottomHeavy ? 1.4 : 0.7,
            ),
    );
  }
}
