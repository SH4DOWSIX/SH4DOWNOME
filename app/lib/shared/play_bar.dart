import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/playback_controls.dart';
import '../engine/engine.dart';
import 'controls/app_icon.dart';
import 'controls/buttons.dart';
import 'theme.dart';

/// The bottom row: Tap, Start or Stop, and a button to go to another screen.
class PlayBar extends ConsumerWidget {
  const PlayBar({
    required this.icon,
    required this.iconLabel,
    required this.onIconPressed,
    super.key,
  });

  static const _rowHeight = 68.0;
  static const height = _rowHeight + 1;

  final AppIcons icon;
  final String iconLabel;
  final VoidCallback? onIconPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPlaying = ref.watch(
      statusProvider.select((status) => status.value?.isPlaying ?? false),
    );
    final controls = ref.read(playbackControlsProvider);
    return Container(
      height: height,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 86,
            child: TextButton(
              label: 'Tap',
              fontSize: 19,
              onPressed: controls.tap,
            ),
          ),
          Expanded(
            child: TextButton(
              label: isPlaying ? 'Stop' : 'Start',
              fontSize: 24,
              color: isPlaying ? AppColors.light : Accent.startOf(context),
              textColor: isPlaying ? AppColors.background : AppColors.white,
              onPressed: controls.startOrStop,
            ),
          ),
          IconButton(
            icon: icon,
            label: iconLabel,
            size: const Size(72, _rowHeight),
            iconSize: 24,
            onPressed: onIconPressed,
          ),
        ],
      ),
    );
  }
}
