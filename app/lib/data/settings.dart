import 'dart:ui' show Color;

import '../engine/engine.dart';
import '../shared/theme.dart';

/// What the user calls the things that hold sections. The Qt app offers the same three.
enum Wording {
  pieces('Piece', 'Pieces'),
  songs('Song', 'Songs'),
  presets('Preset', 'Presets');

  const Wording(this.one, this.many);

  /// With a capital, as at the start of a line.
  final String one;
  final String many;

  /// As in the middle of a line.
  String get oneInText => one.toLowerCase();
  String get manyInText => many.toLowerCase();
}

/// The name of each sound, as the user sees it and the Qt app saves it.
const soundNames = {
  SoundSet.default_: 'Default',
  SoundSet.wooden: 'Wooden',
  SoundSet.wooden2: 'Wooden 2',
  SoundSet.wooden3: 'Wooden 3',
  SoundSet.bongo: 'Bongo',
  SoundSet.cowbell: 'Cowbell',
  SoundSet.digital: 'Digital',
  SoundSet.drum: 'Drum',
  SoundSet.hihat: 'Hihat',
  SoundSet.metal: 'Metal',
};

/// The Beat Window's styles, by name, in the order they are listed.
const styleNames = {
  BeatStyle.dial: 'Dial',
  BeatStyle.score: 'Score',
  BeatStyle.classic: 'Classic',
  BeatStyle.pulse: 'Pulse',
  BeatStyle.sweep: 'Sweep',
  BeatStyle.lcd: 'LCD',
  BeatStyle.stage: 'Stage',
  BeatStyle.polyrhythm: 'Polyrhythm',
};

/// The styles that can draw a section without a polyrhythm.
const plainStyles = [
  BeatStyle.dial,
  BeatStyle.score,
  BeatStyle.classic,
  BeatStyle.pulse,
  BeatStyle.sweep,
  BeatStyle.lcd,
  BeatStyle.stage,
];

/// The styles that can draw a polyrhythm.
const polyrhythmStyles = [
  BeatStyle.dial,
  BeatStyle.classic,
  BeatStyle.polyrhythm,
];

/// How the app looks and sounds, apart from the pieces.
class Settings {
  const Settings({
    this.sound = SoundSet.default_,
    this.volumePercent = 90,
    this.visualSyncMs = 0,
    this.accent = AppColors.accent,
    this.wording = Wording.pieces,
    this.isFullScreen = false,
    this.opensBeatWindow = false,
    this.isBeatWindowOnTop = false,
    this.style = BeatStyle.dial,
    this.polyrhythmStyle = BeatStyle.dial,
    this.ignoredUpdate,
  });

  static const mostVolumePercent = 100;

  /// Bluetooth delays the sound by up to about a third of a second. The picture can only be drawn
  /// later, because beats are known only shortly before they are heard.
  static const mostVisualSyncMs = 500;

  final SoundSet sound;

  /// From 0, which is silent, to [mostVolumePercent].
  final int volumePercent;

  /// How much later than the sound leaves the computer the beat is drawn, from 0 to
  /// [mostVisualSyncMs].
  final int visualSyncMs;

  /// For what is chosen or sounding right now.
  final Color accent;

  final Wording wording;

  /// Whether the app hides the status and navigation bars, on Android. A swipe from the edge shows
  /// them for a moment.
  final bool isFullScreen;

  /// Whether the Beat Window opens inside the app when playback starts, and closes when it stops.
  final bool opensBeatWindow;

  /// Whether the Beat Window in its own window stays above all other windows.
  final bool isBeatWindowOnTop;

  /// How the Beat Window draws a section without a polyrhythm. One of [plainStyles].
  final BeatStyle style;

  /// How the Beat Window draws a polyrhythm. One of [polyrhythmStyles].
  final BeatStyle polyrhythmStyle;

  /// The newer version that the user chose not to hear about when the app starts, such as `5.0.1`.
  final String? ignoredUpdate;

  Settings copyWith({
    SoundSet? sound,
    int? volumePercent,
    int? visualSyncMs,
    Color? accent,
    Wording? wording,
    bool? isFullScreen,
    bool? opensBeatWindow,
    bool? isBeatWindowOnTop,
    BeatStyle? style,
    BeatStyle? polyrhythmStyle,
    String? ignoredUpdate,
  }) => Settings(
    sound: sound ?? this.sound,
    volumePercent: volumePercent ?? this.volumePercent,
    visualSyncMs: visualSyncMs ?? this.visualSyncMs,
    accent: accent ?? this.accent,
    wording: wording ?? this.wording,
    isFullScreen: isFullScreen ?? this.isFullScreen,
    opensBeatWindow: opensBeatWindow ?? this.opensBeatWindow,
    isBeatWindowOnTop: isBeatWindowOnTop ?? this.isBeatWindowOnTop,
    style: style ?? this.style,
    polyrhythmStyle: polyrhythmStyle ?? this.polyrhythmStyle,
    ignoredUpdate: ignoredUpdate ?? this.ignoredUpdate,
  );

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.sound == sound &&
      other.volumePercent == volumePercent &&
      other.visualSyncMs == visualSyncMs &&
      other.accent == accent &&
      other.wording == wording &&
      other.isFullScreen == isFullScreen &&
      other.opensBeatWindow == opensBeatWindow &&
      other.isBeatWindowOnTop == isBeatWindowOnTop &&
      other.style == style &&
      other.polyrhythmStyle == polyrhythmStyle &&
      other.ignoredUpdate == ignoredUpdate;

  @override
  int get hashCode => Object.hash(
    sound,
    volumePercent,
    visualSyncMs,
    accent,
    wording,
    isFullScreen,
    opensBeatWindow,
    isBeatWindowOnTop,
    style,
    polyrhythmStyle,
    ignoredUpdate,
  );
}

/// A colour as `#RRGGBB`.
String colourCode(Color colour) =>
    '#${(colour.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// The colour of a code such as `#1D9A8A` or `1d9a8a`, or null if it is not one.
Color? colourOf(String code) {
  final digits = code.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(digits)) return null;
  return Color(0xFF000000 | int.parse(digits, radix: 16));
}
