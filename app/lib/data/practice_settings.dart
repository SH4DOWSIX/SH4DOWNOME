import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';

/// The practice tools, whether they are on, and their values. They count from the next start.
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

  final bool hasCountIn;
  final bool hasTimer;
  final bool hasSpeedTrainer;

  /// Kept while the timer is off.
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
  }) => PracticeSettings(
    hasCountIn: hasCountIn ?? this.hasCountIn,
    hasTimer: hasTimer ?? this.hasTimer,
    hasSpeedTrainer: hasSpeedTrainer ?? this.hasSpeedTrainer,
    timerSeconds: timerSeconds,
    speedTrainer: speedTrainer,
  );
}

class PracticeSettingsEditor extends Notifier<PracticeSettings> {
  @override
  PracticeSettings build() => const PracticeSettings();

  void switchCountIn() => state = state.copyWith(hasCountIn: !state.hasCountIn);

  void switchTimer() => state = state.copyWith(hasTimer: !state.hasTimer);

  void switchSpeedTrainer() =>
      state = state.copyWith(hasSpeedTrainer: !state.hasSpeedTrainer);
}
