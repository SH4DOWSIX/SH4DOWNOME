import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'pressable.dart';

/// One of a list of things that can each be chosen or not, across the whole sheet.
class CheckRow extends StatelessWidget {
  const CheckRow({
    required this.label,
    required this.isChecked,
    required this.onChanged,
    this.note,
    super.key,
  });

  /// With the line below it.
  static const height = 55.0;
  static const _boxSize = 20.0;
  static const _uncheckedBox = Color(0xFF3B3F45);

  final String label;
  final bool isChecked;

  /// Without it, it cannot be changed.
  final ValueChanged<bool>? onChanged;

  /// Quietly on the right, such as what choosing it does.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    final note = this.note;
    return Pressable(
      label: note == null ? label : '$label, $note',
      isChecked: isChecked,
      onPressed: onChanged == null ? null : () => onChanged(!isChecked),
      child: Disabled(
        isDisabled: onChanged == null,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.selected)),
          ),
          child: Row(
            spacing: 14,
            children: [
              _box(),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18),
                ),
              ),
              if (note != null) Text(note, style: AppText.quiet),
            ],
          ),
        ),
      ),
    );
  }

  Widget _box() => Container(
    width: _boxSize,
    height: _boxSize,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: isChecked ? AppColors.light : _uncheckedBox,
      borderRadius: BorderRadius.circular(2),
    ),
    child: isChecked
        ? const AppIcon(AppIcons.check, size: 16, color: AppColors.background)
        : null,
  );
}
