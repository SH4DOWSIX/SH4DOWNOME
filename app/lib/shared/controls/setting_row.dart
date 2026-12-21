import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'pressable.dart';

/// One line of a sheet: what it is on the left, and its value on the right.
class SettingRow extends StatelessWidget {
  const SettingRow({
    required this.label,
    required this.child,
    this.explanation,
    super.key,
  });

  static const _height = 56.0;

  final String label;
  final String? explanation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final explanation = this.explanation;
    return Container(
      constraints: const BoxConstraints(minHeight: _height),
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
