import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library_editor.dart';
import '../../data/settings_editor.dart';
import '../../data/updates.dart';
import '../../engine/engine.dart';
import '../../shared/controls/message_bar.dart';

/// Something the user should know, such as why there is no sound or that saving fails, or else
/// that a newer version is out. Otherwise there is no line.
class MessageLine extends ConsumerWidget {
  const MessageLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final problem =
        ref.watch(statusProvider.select((status) => status.value?.message)) ??
        ref.watch(libraryProblemProvider) ??
        ref.watch(settingsProblemProvider);
    if (problem != null) return MessageBar(problem);
    final update = ref.watch(announcedUpdateProvider);
    if (update == null) return const SizedBox.shrink();
    final updates = ref.read(updatesProvider.notifier);
    return MessageBar(
      'Version $update is available',
      actions: [
        (label: 'Open', onPressed: () => unawaited(updates.open())),
        (label: 'Later', onPressed: updates.later),
        (label: 'Ignore', onPressed: updates.ignore),
      ],
    );
  }
}
