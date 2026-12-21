import 'package:flutter/widgets.dart';

import '../theme.dart';

/// Choices in columns of the same width, with lines between them. Places at the end stay empty.
class ChoiceGrid extends StatelessWidget {
  const ChoiceGrid({
    required this.columns,
    required this.rowHeight,
    required this.children,
    super.key,
  });

  static const _line = 1.0;

  final int columns;
  final double rowHeight;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.grid,
      child: Padding(
        padding: const EdgeInsets.all(_line),
        child: LayoutBuilder(
          builder: (_, room) => Column(
            spacing: _line,
            children: [
              for (var first = 0; first < children.length; first += columns)
                Row(
                  spacing: _line,
                  children: [
                    for (var column = 0; column < columns; column++)
                      Container(
                        width: _widthOf(column, room.maxWidth),
                        height: rowHeight,
                        color: AppColors.background,
                        child: children.elementAtOrNull(first + column),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Whole pixels, because the lines would be blurred otherwise.
  double _widthOf(int column, double width) {
    double left(int column) =>
        ((width + _line) * column / columns).roundToDouble();
    return left(column + 1) - left(column) - _line;
  }
}
