import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/practice_settings.dart';
import '../../data/settings.dart';
import '../../data/settings_editor.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/controls/value_slider.dart';
import '../../shared/theme.dart';
import '../../shared/time_left.dart';

/// The timer, the speed trainer and the volume. Their values open Timer and speed.
class PracticeBar extends StatelessWidget {
  const PracticeBar({required this.onValuesPressed, super.key});

  final VoidCallback onValuesPressed;

  static const _rowHeight = 52.0;
  static const height = _rowHeight + 1;

  /// Kept free for the volume.
  static const _volumeWidth = 100.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.lines)),
      ),
      child: LayoutBuilder(
        builder: (context, room) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: room.maxWidth - _volumeWidth,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  height: _rowHeight,
                  child: _Tools(onValuesPressed: onValuesPressed),
                ),
              ),
            ),
            const Expanded(child: _Volume()),
          ],
        ),
      ),
    );
  }
}

class _Tools extends ConsumerWidget {
  const _Tools({required this.onValuesPressed});

  final VoidCallback onValuesPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(practiceSettingsProvider);
    final editor = ref.read(practiceSettingsProvider.notifier);
    final trainer = settings.speedTrainer;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(
          label: 'Timer',
          isOn: settings.hasTimer,
          onPressed: editor.switchTimer,
        ),
        TimeLeftBuilder(
          builder: (_, secondsLeft) => _Value(
            name: 'Timer',
            value: minutesAndSeconds(secondsLeft ?? settings.timerSeconds),
            onPressed: onValuesPressed,
          ),
        ),
        TextButton(
          label: 'Speed',
          isOn: settings.hasSpeedTrainer,
          onPressed: editor.switchSpeedTrainer,
        ),
        _Value(
          name: 'Speed trainer',
          value:
              '+${trainer.stepBpm} / ${trainer.barsPerStep} '
              '${trainer.barsPerStep == 1 ? 'bar' : 'bars'}',
          onPressed: onValuesPressed,
        ),
      ],
    );
  }
}

class _Value extends StatelessWidget {
  const _Value({
    required this.name,
    required this.value,
    required this.onPressed,
  });

  final String name;
  final String value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      label: '$name: $value',
      onPressed: onPressed,
      child: Container(
        height: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
          border: Border(right: BorderSide(color: AppColors.lines)),
        ),
        child: Center(widthFactor: 1, child: Text(value, maxLines: 1)),
      ),
    );
  }
}

class _Volume extends ConsumerWidget {
  const _Volume();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        spacing: 6,
        children: [
          const AppIcon(AppIcons.volume, size: 20, color: AppColors.quietText),
          Expanded(
            child: ValueSlider(
              label: 'Volume',
              value: ref.watch(
                settingsProvider.select((settings) => settings.volumePercent),
              ),
              min: 0,
              max: Settings.mostVolumePercent,
              onChanged: ref.read(settingsProvider.notifier).changeVolume,
            ),
          ),
        ],
      ),
    );
  }
}
