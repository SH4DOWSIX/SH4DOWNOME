import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/playback_controls.dart';
import '../engine/engine.dart';
import 'controls/app_icon.dart';
import 'controls/buttons.dart';
import 'controls/pressable.dart';
import 'playhead.dart';
import 'playhead_builder.dart';
import 'theme.dart';

/// The bottom row: Tap, Start or Stop, and a button to go to another screen. While playing, Stop
/// also says where playback is.
class PlayBar extends ConsumerWidget {
  const PlayBar({
    required this.icon,
    required this.iconLabel,
    required this.onIconPressed,
    super.key,
  });

  static const _rowHeight = 68.0;
  static const _wordSize = 24.0;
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
            child: isPlaying
                ? _StopButton(onPressed: controls.startOrStop)
                : TextButton(
                    label: 'Start',
                    fontSize: _wordSize,
                    color: Accent.startOf(context),
                    textColor: AppColors.white,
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

/// Says which beat of the count-in is heard, on a darker red, and then which bar.
class _StopButton extends ConsumerWidget {
  const _StopButton({required this.onPressed});

  static const _countSize = 15.0;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final barsPerStep = ref.watch(
      statusProvider.select(
        (status) => status.value?.practice.speedTrainer?.barsPerStep,
      ),
    );
    return PlayheadBuilder(
      builder: (context, playhead) {
        final isCountIn = playhead?.beat.isCountIn ?? false;
        final count = playhead == null
            ? null
            : countShown(playhead, barsPerStep: barsPerStep);
        final colour = isCountIn ? AppColors.white : AppColors.background;
        return Pressable(
          // Read out on every beat, the count would drown everything else.
          label: 'Stop',
          onPressed: onPressed,
          child: ColoredBox(
            color: isCountIn ? Accent.stageOf(context) : AppColors.light,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: colour, fontWeight: FontWeight.w600),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (count != null)
                      Text(count, style: const TextStyle(fontSize: _countSize)),
                    const Text(
                      'Stop',
                      style: TextStyle(fontSize: PlayBar._wordSize),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
