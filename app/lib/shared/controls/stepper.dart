import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'buttons.dart';
import 'number_field.dart';

/// A number with a button to lower it, one to raise it, and the number itself to type one.
class Stepper extends StatelessWidget {
  const Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.unit,
    super.key,
  });

  static const _buttonSize = Size(48, 44);
  static const _numberWidth = 76.0;

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(border: Border.all(color: AppColors.outline)),
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _button(AppIcons.minus, 'Less: $label', value - 1),
            Container(
              width: _numberWidth,
              height: _buttonSize.height,
              decoration: const BoxDecoration(
                border: Border.symmetric(
                  vertical: BorderSide(color: AppColors.outline),
                ),
              ),
              child: NumberField(
                value: value,
                min: min,
                max: max,
                label: label,
                unit: unit,
                onChanged: onChanged,
                style: AppText.strong.copyWith(fontSize: 20),
              ),
            ),
            _button(AppIcons.plus, 'More: $label', value + 1),
          ],
        ),
      ),
    );
  }

  Widget _button(AppIcons icon, String label, int next) => IconButton(
    icon: icon,
    label: label,
    size: _buttonSize,
    iconSize: 18,
    onPressed: next < min || next > max ? null : () => onChanged(next),
  );
}
