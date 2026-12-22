import 'dart:convert';
import 'dart:ui' show Color;

import '../engine/engine.dart';
import 'settings.dart';

/// The app's own file format. Raise the version when older apps could not read it any more.
const _version = 1;

String writeSettingsFile(Settings settings) => jsonEncode({
  'version': _version,
  'sound': settings.sound.name,
  'volume': settings.volumePercent,
  'visualSyncMs': settings.visualSyncMs,
  'accent': colourCode(settings.accent),
  'wording': settings.wording.name,
  'fullScreen': settings.isFullScreen,
  'opensBeatWindow': settings.opensBeatWindow,
  'beatWindowOnTop': settings.isBeatWindowOnTop,
  'style': settings.style.name,
  'polyrhythmStyle': settings.polyrhythmStyle.name,
  'ignoredUpdate': ?settings.ignoredUpdate,
});

/// Reads what [writeSettingsFile] wrote. A value that cannot be read is left as it starts.
///
/// Throws a [FormatException] if it is not such a file, or one from a newer version of the app.
Settings readSettingsFile(String text) {
  final json = jsonDecode(text);
  if (json is! Map<String, Object?> || json['version'] != _version) {
    throw const FormatException('Not a settings file of this version');
  }
  const start = Settings();
  return Settings(
    sound: _named(SoundSet.values, json['sound']) ?? start.sound,
    volumePercent:
        _number(json['volume'], Settings.mostVolumePercent) ??
        start.volumePercent,
    visualSyncMs:
        _number(json['visualSyncMs'], Settings.mostVisualSyncMs) ??
        start.visualSyncMs,
    accent: _colour(json['accent']) ?? start.accent,
    wording: _named(Wording.values, json['wording']) ?? start.wording,
    isFullScreen: _yesOrNo(json['fullScreen']) ?? start.isFullScreen,
    opensBeatWindow: _yesOrNo(json['opensBeatWindow']) ?? start.opensBeatWindow,
    isBeatWindowOnTop:
        _yesOrNo(json['beatWindowOnTop']) ?? start.isBeatWindowOnTop,
    style: _named(plainStyles, json['style']) ?? start.style,
    polyrhythmStyle:
        _named(polyrhythmStyles, json['polyrhythmStyle']) ??
        start.polyrhythmStyle,
    ignoredUpdate: switch (json['ignoredUpdate']) {
      final String version => version,
      _ => null,
    },
  );
}

/// The Qt app's colour until it was changed. The new designs have another red.
const _qtAccent = '#960000';

/// The Qt app's styles by their number there, apart from the one it starts with, which becomes the
/// Dial of the designs, as its red becomes theirs.
const _qtStyles = {
  1: BeatStyle.pulse,
  2: BeatStyle.sweep,
  3: BeatStyle.lcd,
  4: BeatStyle.stage,
};
const _qtPolyrhythmStyles = {0: BeatStyle.classic};

/// Reads the `settings.ini` of the Qt app. What it does not have, or has wrong, is left as it
/// starts.
Settings readQtSettings(String text) {
  final values = <String, String>{
    for (final line in const LineSplitter().convert(text))
      if (line.split('=') case [final key, ...final value])
        key.trim(): value.join('=').trim(),
  };
  const start = Settings();
  final sound = soundNames.entries
      .where((entry) => entry.value == values['soundSet'])
      .map((entry) => entry.key)
      .firstOrNull;
  final accent = values['accentColor'];
  return Settings(
    sound: sound ?? start.sound,
    volumePercent:
        _number(
          int.tryParse(values['volume'] ?? ''),
          Settings.mostVolumePercent,
        ) ??
        start.volumePercent,
    accent: accent == null || accent.toUpperCase() == _qtAccent
        ? start.accent
        : colourOf(accent) ?? start.accent,
    wording:
        Wording.values
            .where((wording) => wording.one == values['terminology'])
            .firstOrNull ??
        start.wording,
    opensBeatWindow:
        _trueOrFalse(values['beatWindowAuto']) ?? start.opensBeatWindow,
    isBeatWindowOnTop:
        _trueOrFalse(values['alwaysOnTop']) ?? start.isBeatWindowOnTop,
    style:
        _qtStyles[int.tryParse(values['beatWindowSubdivisionStyle'] ?? '')] ??
        start.style,
    polyrhythmStyle:
        _qtPolyrhythmStyles[int.tryParse(
          values['beatWindowPolyrhythmStyle'] ?? '',
        )] ??
        start.polyrhythmStyle,
  );
}

T? _named<T extends Enum>(List<T> values, Object? name) =>
    values.where((value) => value.name == name).firstOrNull;

int? _number(Object? value, int most) =>
    value is int && value >= 0 && value <= most ? value : null;

Color? _colour(Object? code) => code is String ? colourOf(code) : null;

bool? _yesOrNo(Object? value) => value is bool ? value : null;

bool? _trueOrFalse(String? text) => switch (text) {
  'true' => true,
  'false' => false,
  _ => null,
};
