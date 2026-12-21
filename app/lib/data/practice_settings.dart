import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';

/// The practice tools, whether they are on, and their values. Changes are heard straight away
/// while playing.
final practiceSettingsProvider =
    NotifierProvider<PracticeSettingsEditor, PracticeSettings>(
      PracticeSettingsEditor.new,
    );

class PracticeSettings {
  const PracticeSettings({
    this.hasCountIn = false,
    this.hasTimer = false,
    this.hasSpeedTrainer = false,
    this.timerSeconds = 5 * 60,
    this.speedTrainer = const SpeedTrainer(
      barsPerStep: 4,
      stepBpm: 2,
      highestBpm: 180,
    ),
  });

  /// The limits of the Qt app.
  static const longestTimerMinutes = 99;
  static const mostBarsPerStep = 99;
  static const largestStepBpm = 50;

  final bool hasCountIn;
  final bool hasTimer;
  final bool hasSpeedTrainer;

  /// Kept while the timer is off. At least one second.
  final int timerSeconds;

  /// Kept while the speed trainer is off.
  final SpeedTrainer speedTrainer;

  /// Only what is on.
  Practice get practice => Practice(
    hasCountIn: hasCountIn,
    timerSeconds: hasTimer ? timerSeconds : null,
    speedTrainer: hasSpeedTrainer ? speedTrainer : null,
  );

  PracticeSettings copyWith({
    bool? hasCountIn,
    bool? hasTimer,
    bool? hasSpeedTrainer,
    int? timerSeconds,
    SpeedTrainer? speedTrainer,
  }) => PracticeSettings(
    hasCountIn: hasCountIn ?? this.hasCountIn,
    hasTimer: hasTimer ?? this.hasTimer,
    hasSpeedTrainer: hasSpeedTrainer ?? this.hasSpeedTrainer,
    timerSeconds: timerSeconds ?? this.timerSeconds,
    speedTrainer: speedTrainer ?? this.speedTrainer,
  );

  @override
  bool operator ==(Object other) =>
      other is PracticeSettings &&
      other.hasCountIn == hasCountIn &&
      other.hasTimer == hasTimer &&
      other.hasSpeedTrainer == hasSpeedTrainer &&
      other.timerSeconds == timerSeconds &&
      other.speedTrainer == speedTrainer;

  @override
  int get hashCode => Object.hash(
    hasCountIn,
    hasTimer,
    hasSpeedTrainer,
    timerSeconds,
    speedTrainer,
  );
}

class PracticeSettingsEditor extends Notifier<PracticeSettings> {
  @override
  PracticeSettings build() => const PracticeSettings();

  void switchCountIn() =>
      _change(state.copyWith(hasCountIn: !state.hasCountIn));

  void switchTimer() => _change(state.copyWith(hasTimer: !state.hasTimer));

  void switchSpeedTrainer() =>
      _change(state.copyWith(hasSpeedTrainer: !state.hasSpeedTrainer));

  /// Keeps the other part as it is, and the timer at least one second long.
  void changeTimer({int? minutes, int? seconds}) {
    final total =
        (minutes ?? state.timerSeconds ~/ 60) * 60 +
        (seconds ?? state.timerSeconds % 60);
    final longest = PracticeSettings.longestTimerMinutes * 60 + 59;
    _change(state.copyWith(timerSeconds: total.clamp(1, longest)));
  }

  void changeSpeedTrainer({int? barsPerStep, int? stepBpm, int? highestBpm}) {
    final trainer = state.speedTrainer;
    _change(
      state.copyWith(
        speedTrainer: SpeedTrainer(
          barsPerStep: (barsPerStep ?? trainer.barsPerStep).clamp(
            1,
            PracticeSettings.mostBarsPerStep,
          ),
          stepBpm: (stepBpm ?? trainer.stepBpm).clamp(
            1,
            PracticeSettings.largestStepBpm,
          ),
          highestBpm: (highestBpm ?? trainer.highestBpm).clamp(
            Engine.slowestTempo,
            Engine.fastestTempo,
          ),
        ),
      ),
    );
  }

  /// Puts back what there was before, as X does.
  void restore(PracticeSettings settings) => _change(settings);

  void _change(PracticeSettings settings) {
    final before = state.practice;
    state = settings;
    final isPlaying = ref.read(statusProvider).value?.isPlaying ?? false;
    if (isPlaying && settings.practice != before) {
      ref.read(engineProvider).changePractice(settings.practice);
    }
  }
}
