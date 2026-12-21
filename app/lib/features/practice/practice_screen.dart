import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/practice_settings.dart';
import '../../engine/engine.dart';
import '../../shared/controls/setting_row.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/controls/stepper.dart';

/// The timer, the speed trainer and the count-in. Changes are heard straight away, and X puts back
/// what there was.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  static const _top = SizedBox(height: 12);
  static const _gap = SizedBox(height: 26);

  /// What X puts back.
  late final PracticeSettings _before;

  @override
  void initState() {
    super.initState();
    _before = ref.read(practiceSettingsProvider);
  }

  PracticeSettingsEditor get _editor =>
      ref.read(practiceSettingsProvider.notifier);

  void _putBack() {
    _editor.restore(_before);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(practiceSettingsProvider);
    return Sheet(
      title: 'Timer and speed',
      onClose: _putBack,
      onDone: widget.onClose,
      child: SheetContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top,
            ..._timer(settings),
            _gap,
            ..._speedTrainer(settings.hasSpeedTrainer, settings.speedTrainer),
            _gap,
            SwitchRow(
              label: 'Count-in',
              explanation: 'One bar of clicks before you start',
              isOn: settings.hasCountIn,
              onChanged: (_) => _editor.switchCountIn(),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _timer(PracticeSettings settings) {
    final minutes = settings.timerSeconds ~/ 60;
    final seconds = settings.timerSeconds % 60;
    return [
      SwitchRow(
        label: 'Timer',
        explanation: 'Stops playback when it reaches zero',
        isOn: settings.hasTimer,
        onChanged: (_) => _editor.switchTimer(),
      ),
      _row(
        'Minutes',
        Stepper(
          label: 'Minutes',
          value: minutes,
          // The timer is never shorter than a second.
          min: seconds == 0 ? 1 : 0,
          max: PracticeSettings.longestTimerMinutes,
          onChanged: (minutes) => _editor.changeTimer(minutes: minutes),
        ),
      ),
      _row(
        'Seconds',
        Stepper(
          label: 'Seconds',
          value: seconds,
          min: minutes == 0 ? 1 : 0,
          max: 59,
          minDigits: 2,
          onChanged: (seconds) => _editor.changeTimer(seconds: seconds),
        ),
      ),
    ];
  }

  List<Widget> _speedTrainer(bool isOn, SpeedTrainer trainer) => [
    SwitchRow(
      label: 'Speed trainer',
      explanation: 'Raises the tempo while you play',
      isOn: isOn,
      onChanged: (_) => _editor.switchSpeedTrainer(),
    ),
    _row(
      'Every',
      Stepper(
        label: 'Every',
        value: trainer.barsPerStep,
        min: 1,
        max: PracticeSettings.mostBarsPerStep,
        unit: trainer.barsPerStep == 1 ? 'bar' : 'bars',
        onChanged: (bars) => _editor.changeSpeedTrainer(barsPerStep: bars),
      ),
    ),
    _row(
      'Add',
      Stepper(
        label: 'Add',
        value: trainer.stepBpm,
        min: 1,
        max: PracticeSettings.largestStepBpm,
        unit: 'BPM',
        onChanged: (bpm) => _editor.changeSpeedTrainer(stepBpm: bpm),
      ),
    ),
    _row(
      'Stop at',
      Stepper(
        label: 'Stop at',
        value: trainer.highestBpm,
        min: Engine.slowestTempo,
        max: Engine.fastestTempo,
        unit: 'BPM',
        onChanged: (bpm) => _editor.changeSpeedTrainer(highestBpm: bpm),
      ),
    ),
  ];

  Widget _row(String label, Widget stepper) =>
      SettingRow(label: label, child: stepper);
}
