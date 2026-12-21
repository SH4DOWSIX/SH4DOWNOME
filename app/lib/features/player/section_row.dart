import 'package:flutter/widgets.dart';

import '../../data/piece.dart';
import '../../engine/engine.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/notation/notation.dart';
import '../../shared/theme.dart';

/// One section in the list, with the ratio of its polyrhythm or the notes of its subdivision.
/// Press it to choose it, and again to rename it.
class SectionRow extends StatelessWidget {
  const SectionRow({
    required this.number,
    required this.section,
    required this.isSelected,
    required this.onPressed,
    super.key,
  });

  static const height = 34.0;
  static const _notationHeight = 28.0;

  /// Where most rhythms fit, so that the time signatures are below each other.
  static const _notationWidth = 48.0;

  /// Longer rhythms are drawn smaller.
  static const _widestNotation = 80.0;

  final int number;
  final Section section;
  final bool isSelected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final time = '${section.timeTop}/${section.timeBottom}';
    final weight = isSelected ? AppText.strong : null;
    final polyrhythm = section.polyrhythm;
    return Pressable(
      label:
          '$number, ${section.label}, $time, ${section.bpm} BPM'
          '${isSelected ? ', rename' : ''}',
      isSelected: isSelected,
      onPressed: onPressed,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: isSelected ? AppColors.white : null),
        child: Container(
          height: height,
          padding: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.selected : null,
            border: const Border(bottom: BorderSide(color: AppColors.selected)),
          ),
          child: Row(
            spacing: 10,
            children: [
              Container(
                width: 3,
                color: isSelected ? Accent.of(context) : AppColors.outline,
              ),
              _Fitted(
                width: 18,
                alignment: Alignment.centerLeft,
                child: Text('$number', style: AppText.quiet),
              ),
              Expanded(
                child: Text(
                  section.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: weight,
                ),
              ),
              Text(time, style: AppText.quiet),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: _notationWidth,
                  maxWidth: _widestNotation,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: polyrhythm == null
                      ? Notation(section.notes, height: _notationHeight)
                      : Text(polyrhythm.ratio, style: AppText.quiet),
                ),
              ),
              _Fitted(
                width: 36,
                alignment: Alignment.centerRight,
                child: Text('${section.bpm}', style: weight),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fitted extends StatelessWidget {
  const _Fitted({
    required this.width,
    required this.alignment,
    required this.child,
  });

  final double width;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child),
  );
}
