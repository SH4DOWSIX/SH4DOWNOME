import 'package:flutter/widgets.dart';

import '../../shared/controls/app_icon.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/theme.dart';

/// The accent colours to choose from, and a button to make another.
class AccentRow extends StatelessWidget {
  const AccentRow({
    required this.accent,
    required this.onChosen,
    required this.onOtherPressed,
    super.key,
  });

  /// With the line below it.
  static const _height = 61.0;
  static const _swatch = Size.square(44);

  final Color accent;
  final ValueChanged<Color> onChosen;
  final VoidCallback onOtherPressed;

  @override
  Widget build(BuildContext context) {
    final isOther = !AppColors.accentChoices.containsValue(accent);
    return Container(
      constraints: const BoxConstraints(minHeight: _height),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        spacing: 6,
        children: [
          const Expanded(
            child: ExcludeSemantics(
              child: Text('Accent', style: TextStyle(fontSize: 17)),
            ),
          ),
          for (final MapEntry(key: name, value: colour)
              in AppColors.accentChoices.entries)
            Pressable(
              label: 'Accent: $name',
              isSelected: colour == accent,
              onPressed: () => onChosen(colour),
              child: _Swatch(colour: colour, isChosen: colour == accent),
            ),
          Pressable(
            label: 'Accent: custom colour',
            isSelected: isOther,
            onPressed: onOtherPressed,
            // A colour of one's own shows here once it is chosen.
            child: _Swatch(
              colour: isOther ? accent : null,
              isChosen: isOther,
              child: const AppIcon(AppIcons.plus, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.colour, required this.isChosen, this.child});

  static const _chosenWidth = 3.0;

  final Color? colour;
  final bool isChosen;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AccentRow._swatch.width,
      height: AccentRow._swatch.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colour,
        border: isChosen
            ? Border.all(color: AppColors.white, width: _chosenWidth)
            : colour == null
            ? Border.all(color: AppColors.strongOutline)
            : null,
      ),
      child: child,
    );
  }
}
