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

/// How the app looks and sounds, apart from the pieces.
class Settings {
  const Settings({
    this.sound = SoundSet.default_,
    this.volumePercent = 90,
    this.visualSyncMs = 0,
    this.accent = AppColors.accent,
    this.wording = Wording.pieces,
    this.opensBeatWindow = false,
    this.isBeatWindowOnTop = false,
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

  /// Whether the Beat Window opens inside the app when playback starts, and closes when it stops.
  final bool opensBeatWindow;

  /// Whether the Beat Window in its own window stays above all other windows.
  final bool isBeatWindowOnTop;

  Settings copyWith({
    SoundSet? sound,
    int? volumePercent,
    int? visualSyncMs,
    Color? accent,
    Wording? wording,
    bool? opensBeatWindow,
    bool? isBeatWindowOnTop,
  }) => Settings(
    sound: sound ?? this.sound,
    volumePercent: volumePercent ?? this.volumePercent,
    visualSyncMs: visualSyncMs ?? this.visualSyncMs,
    accent: accent ?? this.accent,
    wording: wording ?? this.wording,
    opensBeatWindow: opensBeatWindow ?? this.opensBeatWindow,
    isBeatWindowOnTop: isBeatWindowOnTop ?? this.isBeatWindowOnTop,
  );

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.sound == sound &&
      other.volumePercent == volumePercent &&
      other.visualSyncMs == visualSyncMs &&
      other.accent == accent &&
      other.wording == wording &&
      other.opensBeatWindow == opensBeatWindow &&
      other.isBeatWindowOnTop == isBeatWindowOnTop;

  @override
  int get hashCode => Object.hash(
    sound,
    volumePercent,
    visualSyncMs,
    accent,
    wording,
    opensBeatWindow,
    isBeatWindowOnTop,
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
