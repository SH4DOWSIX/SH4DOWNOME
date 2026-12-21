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
    this.minDigits = 1,
    super.key,
  }) : choices = null;

  /// Only has these numbers, from low to high.
  Stepper.among(
    List<int> this.choices, {
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  }) : min = choices.first,
       max = choices.last,
       unit = null,
       minDigits = 1;

  static const _buttonSize = Size(48, 44);
  static const _numberWidth = 76.0;

  final String label;
  final int value;
  final int min;
  final int max;
  final List<int>? choices;
  final ValueChanged<int> onChanged;
  final String? unit;

  /// See [NumberField.minDigits].
  final int minDigits;

  int get _lower =>
      choices?.lastWhere((choice) => choice < value, orElse: () => min - 1) ??
      value - 1;

  int get _higher =>
      choices?.firstWhere((choice) => choice > value, orElse: () => max + 1) ??
      value + 1;

  int _nearest(int typed) =>
      choices?.reduce(
        (a, b) => (b - typed).abs() < (a - typed).abs() ? b : a,
      ) ??
      typed;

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
            _button(AppIcons.minus, 'Less: $label', _lower),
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
                minDigits: minDigits,
                onChanged: (typed) => onChanged(_nearest(typed)),
                style: AppText.strong.copyWith(fontSize: 20),
              ),
            ),
            _button(AppIcons.plus, 'More: $label', _higher),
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
