import 'dart:ui' show Color;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'saver.dart';
import 'settings.dart';
import 'settings_store.dart';

/// Set where the app starts.
final loadedSettingsProvider = Provider<LoadedSettings>(
  (ref) => throw StateError('The settings have not been loaded'),
);

/// Set where the app starts.
final settingsStoreProvider = Provider<SettingsStore>(
  (ref) => throw StateError('There is no place to save to'),
);

/// [settingsSaverProvider] saves every change. Each is heard and seen at once.
final settingsProvider = NotifierProvider<SettingsEditor, Settings>(
  SettingsEditor.new,
);

class SettingsEditor extends Notifier<Settings> {
  @override
  Settings build() => ref.watch(loadedSettingsProvider).settings;

  Engine get _engine => ref.read(engineProvider);

  /// Plays one click of it, unless playback lets it be heard anyway.
  void trySound(SoundSet sound) {
    state = state.copyWith(sound: sound);
    _engine.trySound(sound);
  }

  void changeVolume(int percent) {
    state = state.copyWith(volumePercent: percent);
    _engine.changeVolume(percent);
  }

  void changeVisualSync(int ms) => state = state.copyWith(visualSyncMs: ms);

  void changeAccent(Color accent) => state = state.copyWith(accent: accent);

  void changeWording(Wording wording) =>
      state = state.copyWith(wording: wording);

  void showFullScreen({required bool isFullScreen}) =>
      state = state.copyWith(isFullScreen: isFullScreen);

  void changeOpensBeatWindow({required bool opens}) =>
      state = state.copyWith(opensBeatWindow: opens);

  void keepBeatWindowOnTop({required bool isOnTop}) {
    state = state.copyWith(isBeatWindowOnTop: isOnTop);
    _engine.keepBeatWindowOnTop(isOnTop);
  }

  /// The style for sections without a polyrhythm, or with one.
  void changeStyle(BeatStyle style, {required bool forPolyrhythm}) =>
      state = forPolyrhythm
      ? state.copyWith(polyrhythmStyle: style)
      : state.copyWith(style: style);

  /// Not to hear about this newer version when the app starts.
  void ignoreUpdate(String version) =>
      state = state.copyWith(ignoredUpdate: version);

  /// Puts back settings from before, as X does. An ignored update stays ignored, because it is not
  /// chosen in Settings. Only what changed is sent to the engine.
  void putBack(Settings settings) {
    final now = state;
    if (settings.sound != now.sound) _engine.changeSound(settings.sound);
    if (settings.volumePercent != now.volumePercent) {
      _engine.changeVolume(settings.volumePercent);
    }
    if (settings.isBeatWindowOnTop != now.isBeatWindowOnTop) {
      _engine.keepBeatWindowOnTop(settings.isBeatWindowOnTop);
    }
    state = settings.copyWith(ignoredUpdate: now.ignoredUpdate);
  }
}

/// What the user calls the things that hold sections.
final wordingProvider = Provider<Wording>(
  (ref) => ref.watch(settingsProvider.select((settings) => settings.wording)),
);

/// What is wrong with loading or saving the settings, if anything.
final settingsProblemProvider = NotifierProvider<SettingsProblem, String?>(
  SettingsProblem.new,
);

class SettingsProblem extends Notifier<String?> {
  static const _notSaved = 'Your settings could not be saved';

  @override
  String? build() => ref.watch(loadedSettingsProvider).problem;

  void _showSaved({required bool isSaved}) {
    if (!isSaved) {
      state = _notSaved;
    } else if (state == _notSaved) {
      state = null;
    }
  }
}

/// Saves for as long as someone listens to it.
final settingsSaverProvider = Provider<Saver>((ref) {
  final saver = Saver(() async {
    final settings = ref.read(settingsProvider);
    var isSaved = true;
    try {
      await ref.read(settingsStoreProvider).save(settings);
    } on Exception {
      isSaved = false;
    }
    if (!ref.mounted) return;
    ref.read(settingsProblemProvider.notifier)._showSaved(isSaved: isSaved);
  });
  ref.listen(settingsProvider, (_, _) => saver.saveSoon());
  ref.onDispose(saver.cancel);
  return saver;
});
