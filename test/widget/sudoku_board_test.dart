import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logic9/app/theme/app_colors.dart';
import 'package:logic9/app/theme/app_theme.dart';
import 'package:logic9/application/game/game_state.dart';
import 'package:logic9/features/game/presentation/game_view_data.dart';
import 'package:logic9/features/game/presentation/widgets/sudoku_board.dart';

void main() {
  testWidgets('paints one continuous rounded frame above the grid', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: SizedBox(
              width: 320,
              height: 320,
              child: SudokuBoardView(
                view: GameViewData(state: GameState.idle()),
                onCellTap: null,
              ),
            ),
          ),
        ),
      ),
    );

    final board = tester.widget<Container>(
      find.byKey(const Key('sudoku-board-frame')),
    );
    final surface = board.decoration! as BoxDecoration;
    final frame = board.foregroundDecoration! as BoxDecoration;

    // The stroke is painted after the opaque cells, so no arc can be covered.
    expect(board.foregroundDecoration, isNotNull);
    expect(frame.border, Border.all(color: AppColors.boardBorder, width: 1.5));
    expect(frame.borderRadius, BorderRadius.circular(12));
    expect(surface.border, isNull);
    expect(surface.borderRadius, frame.borderRadius);
    expect(surface.color, AppColors.boardSurface);

    // The grid keeps its previous inset so its size and geometry do not move.
    expect(board.padding, const EdgeInsets.all(1.5));
    expect(board.clipBehavior, Clip.antiAlias);
  });
}
