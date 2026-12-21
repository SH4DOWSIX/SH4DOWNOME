import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings.dart';
import '../../data/settings_editor.dart';
import '../../shared/controls/choice_row.dart';
import '../../shared/controls/sheet.dart';

/// Press a sound to choose it and hear it. X goes back to Settings.
class SoundScreen extends ConsumerWidget {
  const SoundScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(settingsProvider.select((s) => s.sound));
    return Sheet(
      title: 'Click sound',
      onClose: onClose,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final MapEntry(key: sound, value: name) in soundNames.entries)
              ChoiceRow(
                label: name,
                isChosen: sound == chosen,
                onPressed: () =>
                    ref.read(settingsProvider.notifier).trySound(sound),
              ),
          ],
        ),
      ),
    );
  }
}

/// What the things that hold sections are called. Choosing one goes back to Settings.
class WordingScreen extends ConsumerWidget {
  const WordingScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(settingsProvider.select((s) => s.wording));
    return Sheet(
      title: 'Call them',
      onClose: onClose,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final wording in Wording.values)
              ChoiceRow(
                label: wording.many,
                isChosen: wording == chosen,
                onPressed: () {
                  ref.read(settingsProvider.notifier).changeWording(wording);
                  onClose();
                },
              ),
          ],
        ),
      ),
    );
  }
}
