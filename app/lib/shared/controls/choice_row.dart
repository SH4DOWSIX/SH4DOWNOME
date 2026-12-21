import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'pressable.dart';

/// One of a list of choices, across the whole sheet. The chosen one is marked.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    required this.label,
    required this.isChosen,
    required this.onPressed,
    super.key,
  });

  /// With the line below it.
  static const _height = 55.0;
  static const _markWidth = 3.0;

  final String label;
  final bool isChosen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      label: label,
      isSelected: isChosen,
      onPressed: onPressed,
      child: Container(
        height: _height,
        decoration: BoxDecoration(
          color: isChosen ? AppColors.selected : null,
          border: const Border(bottom: BorderSide(color: AppColors.lines)),
        ),
        child: Row(
          children: [
            Container(
              width: _markWidth,
              color: isChosen ? Accent.of(context) : null,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 16 - _markWidth),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: isChosen ? FontWeight.w600 : null,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
