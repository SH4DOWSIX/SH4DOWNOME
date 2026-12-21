import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'piece_editor.dart';
import 'practice_settings.dart';
import 'tap_tempo.dart';

final playbackControlsProvider = Provider<PlaybackControls>((ref) {
  final controls = PlaybackControls._(ref);
  ref.onDispose(controls._forgetToResume);
  return controls;
});

/// Start, Stop and Tap, wherever those buttons are.
class PlaybackControls {
  PlaybackControls._(this._ref);

  final Ref _ref;
  final _tapTempo = TapTempo();

  /// Runs while playback waits for the last tap.
  Timer? _resume;

  Engine get _engine => _ref.read(engineProvider);

  bool get _isPlaying => _ref.read(statusProvider).value?.isPlaying ?? false;

  void startOrStop() {
    if (_isPlaying) {
      stop();
    } else {
      _forgetToResume();
      _start();
    }
  }

  /// Also when it waits for the last tap.
  void stop() {
    _forgetToResume();
    if (_isPlaying) _engine.stop();
  }

  /// Sets the tempo to that of the last taps. Playback is silent while tapping, and goes on after
  /// the last tap.
  void tap() {
    final bpm = _tapTempo.tap(_engine.nowUs());
    if (_isPlaying || _resume != null) {
      _engine.stop();
      _forgetToResume();
      _resume = Timer(TapTempo.longestGap, () {
        _resume = null;
        _start();
      });
    }
    if (bpm != null) _ref.read(pieceProvider.notifier).changeTempo(bpm);
  }

  void _start() => _engine.start(_ref.read(practiceSettingsProvider).practice);

  void _forgetToResume() {
    _resume?.cancel();
    _resume = null;
  }
}
