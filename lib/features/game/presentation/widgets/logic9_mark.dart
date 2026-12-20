import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

/// A small, quiet Logic9 mark drawn entirely with widgets.
class Logic9Mark extends StatelessWidget {
  const Logic9Mark({super.key, this.size = 42});

  final double size;

  static const List<bool> _pattern = <bool>[
    true,
    false,
    true,
    false,
    true,
    false,
    true,
    false,
    true,
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.19),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gap = constraints.maxWidth * 0.1;
          final cellSize = (constraints.maxWidth - gap * 2) / 3;
          return Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              for (var row = 0; row < 3; row++)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    for (var column = 0; column < 3; column++)
                      Container(
                        width: cellSize,
                        height: cellSize,
                        decoration: BoxDecoration(
                          color: _pattern[row * 3 + column]
                              ? AppColors.primaryText
                              : AppColors.primaryText.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(cellSize * 0.18),
                        ),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
