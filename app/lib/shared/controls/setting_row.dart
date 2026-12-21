import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'pressable.dart';
import 'value_slider.dart';

/// The name above a group of rows.
class SettingsHeading extends StatelessWidget {
  const SettingsHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: AppText.quiet.copyWith(fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

/// One line of a sheet: what it is on the left, and its value on the right.
class SettingRow extends StatelessWidget {
  const SettingRow({
    required this.label,
    required this.child,
    this.explanation,
    this.height = 56,
    super.key,
  });

  final String label;
  final String? explanation;
  final Widget child;

  /// At least, above the line below it.
  final double height;

  @override
  Widget build(BuildContext context) {
    final explanation = this.explanation;
    return Container(
      constraints: BoxConstraints(minHeight: height + 1),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 17)),
                if (explanation != null)
                  Text(explanation, style: AppText.quiet),
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// A line of a sheet that switches something on and off.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    required this.label,
    required this.isOn,
    required this.onChanged,
    this.explanation,
    super.key,
  });

  final String label;
  final String? explanation;
  final bool isOn;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      label: label,
      isOn: isOn,
      onPressed: () => onChanged(!isOn),
      child: SettingRow(
        label: label,
        explanation: explanation,
        // In the designs, a switch is a button that holds its line within 56 pixels.
        height: 55,
        child: _Switch(isOn: isOn),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.isOn});

  static const _offOutline = Color(0xFF767C84);

  final bool isOn;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 24,
      padding: const EdgeInsets.all(3),
      alignment: isOn ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: isOn ? AppColors.light : null,
        border: Border.all(color: isOn ? AppColors.light : _offOutline),
      ),
      child: Container(
        width: 18,
        color: isOn ? AppColors.background : AppColors.quietText,
      ),
    );
  }
}

/// A line of a sheet that opens another screen. Its value is shown before the arrow.
class LinkRow extends StatelessWidget {
  const LinkRow({
    required this.label,
    required this.onPressed,
    this.value,
    super.key,
  });

  final String label;
  final String? value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return Pressable(
      label: value == null ? label : '$label: $value',
      onPressed: onPressed,
      child: SettingRow(
        label: label,
        // In the designs, it is a button that holds its line within 56 pixels.
        height: 55,
        child: Row(
          spacing: 8,
          children: [
            if (value != null)
              Text(
                value,
                style: const TextStyle(
                  fontSize: 17,
                  color: AppColors.quietText,
                ),
              ),
            const AppIcon(AppIcons.next, size: 18, color: AppColors.quietText),
          ],
        ),
      ),
    );
  }
}

/// A line of a sheet with a slider, and the value it gives on the right.
class SliderRow extends StatelessWidget {
  const SliderRow({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
    this.min = 0,
    this.unit,
    this.labelWidth = 92,
    this.showsValue = true,
    super.key,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  /// After the value, such as ms.
  final String? unit;
  final double labelWidth;

  /// Whether the value is written on the right.
  final bool showsValue;

  @override
  Widget build(BuildContext context) {
    final unit = this.unit;
    return Container(
      constraints: const BoxConstraints(minHeight: 57),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        spacing: 12,
        children: [
          SizedBox(
            width: labelWidth,
            child: ExcludeSemantics(
              child: Text(label, style: const TextStyle(fontSize: 17)),
            ),
          ),
          Expanded(
            child: ValueSlider(
              label: label,
              value: value,
              min: min,
              max: max,
              unit: unit,
              onChanged: onChanged,
            ),
          ),
          // Wider for the longest values, such as 500 ms.
          if (showsValue)
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44),
              child: ExcludeSemantics(
                child: Text(
                  unit == null ? '$value' : '$value $unit',
                  textAlign: TextAlign.right,
                  style: AppText.strong.copyWith(fontSize: 17),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
