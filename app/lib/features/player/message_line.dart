import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library_editor.dart';
import '../../data/settings_editor.dart';
import '../../engine/engine.dart';
import '../../shared/theme.dart';

/// Something the user should know, such as why there is no sound or that saving fails. Otherwise there is no line.
class MessageLine extends ConsumerWidget {
  const MessageLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message =
        ref.watch(statusProvider.select((status) => status.value?.message)) ??
        ref.watch(libraryProblemProvider) ??
        ref.watch(settingsProblemProvider);
    if (message == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: const BoxDecoration(
          color: AppColors.selected,
          border: Border(top: BorderSide(color: AppColors.lines)),
        ),
        child: Text(
          message,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }
}
