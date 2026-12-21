import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_editor.dart';
import '../../engine/engine.dart';
import '../../shared/controls/setting_row.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/theme.dart';

/// Only what the Beat Window needs. The other settings come in phase 5.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Sheet(
      title: 'Settings',
      onClose: onClose,
      onDone: onClose,
      // Android has no windows.
      child: defaultTargetPlatform == TargetPlatform.windows
          ? const SheetContent(child: _BeatWindowSettings())
          : const SizedBox.shrink(),
    );
  }
}

class _BeatWindowSettings extends ConsumerWidget {
  const _BeatWindowSettings();

  static const _onlyHere = 'Windows only';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(statusProvider).value;
    final engine = ref.read(engineProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 4),
          child: Text(
            'Beat Window',
            style: AppText.quiet.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
        SwitchRow(
          label: 'Open in its own window',
          explanation: _onlyHere,
          isOn: status?.isBeatWindowOpen ?? false,
          onChanged: (isOpen) =>
              isOpen ? engine.openBeatWindow() : engine.closeBeatWindow(),
        ),
        SwitchRow(
          label: 'Always on top',
          explanation: _onlyHere,
          isOn: ref.watch(
            settingsProvider.select((settings) => settings.isBeatWindowOnTop),
          ),
          onChanged: (isOnTop) => ref
              .read(settingsProvider.notifier)
              .keepBeatWindowOnTop(isOnTop: isOnTop),
        ),
      ],
    );
  }
}
