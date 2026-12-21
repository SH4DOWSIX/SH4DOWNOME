import 'package:flutter/widgets.dart';

import '../../shared/controls/setting_row.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/keyboard_shortcuts.dart';
import '../../shared/theme.dart';

/// What each key does. They cannot be changed. X goes back to Settings.
class ShortcutsScreen extends StatelessWidget {
  const ShortcutsScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Sheet(
      title: 'Keyboard shortcuts',
      onClose: onClose,
      child: SheetContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final shortcut in KeyboardShortcut.values)
              MergeSemantics(
                child: SettingRow(
                  label: shortcut.action,
                  child: Text(
                    shortcut.keys,
                    style: const TextStyle(
                      fontSize: 17,
                      color: AppColors.quietText,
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
