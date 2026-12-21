import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'pressable.dart';

/// A button with only an icon. Its name shows when the mouse stays on it, and never takes a click
/// from what is under it.
class IconButton extends StatelessWidget {
  const IconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = const Size.square(44),
    this.iconSize = 22,
    super.key,
  });

  static const _tooltipDelay = Duration(milliseconds: 1500);

  final AppIcons icon;
  final String label;
  final VoidCallback? onPressed;
  final Size size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return RawTooltip(
      // The button already says its name.
      semanticsTooltip: null,
      hoverDelay: _tooltipDelay,
      ignorePointer: true,
      tooltipBuilder: (_, _) => _Tooltip(label),
      child: Pressable(
        label: label,
        onPressed: _pressed,
        child: SizedBox.fromSize(
          size: size,
          child: Center(child: AppIcon(icon, size: iconSize)),
        ),
      ),
    );
  }

  // The keyboard can press it while the name shows.
  VoidCallback? get _pressed => switch (onPressed) {
    final onPressed? => () {
      RawTooltip.dismissAllToolTips();
      onPressed();
    },
    null => null,
  };
}

class _Tooltip extends StatelessWidget {
  const _Tooltip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.selected,
        border: Border.all(color: AppColors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(text, style: AppText.normal.copyWith(fontSize: 14)),
      ),
    );
  }
}

/// A button with a word on it. Fills the space it is given.
class TextButton extends StatelessWidget {
  const TextButton({
    required this.label,
    required this.onPressed,
    this.color,
    this.textColor,
    this.fontSize = 16,
    this.fontWeight = FontWeight.w600,
    this.isOn,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.meaning,
    super.key,
  });

  final String label;

  /// What a screen reader says, if the label alone does not tell.
  final String? meaning;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? textColor;
  final double fontSize;
  final FontWeight fontWeight;

  /// For a button that switches something on and off. It is light while on.
  final bool? isOn;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final isLit = isOn ?? false;
    return Pressable(
      label: meaning ?? label,
      onPressed: onPressed,
      isOn: isOn,
      child: ColoredBox(
        color: isLit ? AppColors.light : color ?? const Color(0x00000000),
        child: Padding(
          padding: padding,
          child: Center(
            widthFactor: 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: fontWeight,
                  color: isLit ? AppColors.background : textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
