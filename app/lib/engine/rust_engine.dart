import 'dart:async';
import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;

import 'engine.dart';
import 'generated/api.dart' as api;
import 'generated/frb_generated.dart';
import 'generated/section.dart' as sections;

/// The real engine. Only the main window has a player. The Beat Window is told what happens.
class RustEngine implements Engine {
  RustEngine._();

  static final _library = Platform.isAndroid
      ? 'libsh4downome_bridge.so'
      : 'sh4downome_bridge.dll';
  static const _largestByte = 255;
  static const _largestTwoBytes = 65535;

  /// The library is loaded the first time only. After [close], another engine can be loaded, as
  /// when the whole-app tests open the app again.
  static Future<RustEngine> load({String? library}) async {
    if (!RustLib.instance.initialized) {
      await RustLib.init(
        externalLibrary: ExternalLibrary.open(library ?? _library),
      );
    }
    return RustEngine._();
  }

  /// Gets ready to play this section. For the main window.
  void open({
    required Section section,
    required SoundSet sound,
    required int volumePercent,
  }) => api.openPlayer(
    section: section,
    sound: sound,
    volumePercent: volumePercent,
  );

  /// Has the main window tell this one what happens. For the Beat Window.
  void followMainWindow() => api.followMainWindow();

  @override
  void start(Practice practice) => api.start(practice: practice);

  @override
  void changePractice(Practice practice) =>
      api.changePractice(practice: practice);

  @override
  void stop() => api.stop();

  @override
  void changeTempo(int bpm) => api.changeTempo(bpm: bpm);

  @override
  void changeSection(Section section) => api.changeSection(section: section);

  @override
  void changeRhythm(Section section) => api.changeRhythm(section: section);

  @override
  void changeAccents(List<bool> accents) => api.changeAccents(accents: accents);

  @override
  void changeVolume(int percent) => api.changeVolume(percent: percent);

  @override
  void changeSound(SoundSet sound) => api.changeSound(sound: sound);

  @override
  void trySound(SoundSet sound) => api.trySound(sound: sound);

  @override
  bool canPlay(Section section) {
    if (!_fitsRust(section) ||
        section.bpm < Engine.slowestTempo ||
        section.bpm > Engine.fastestTempo) {
      return false;
    }
    try {
      sections.barOf(section: section);
      return true;
    } on Object {
      // The engine says why as a text, which is not an exception.
      return false;
    }
  }

  @override
  bool isCompound(int timeTop, int timeBottom) =>
      sections.isCompound(timeTop: timeTop, timeBottom: timeBottom);

  @override
  int beatsInBar(int timeTop, int timeBottom) =>
      sections.beatsInBar(timeTop: timeTop, timeBottom: timeBottom);

  @override
  bool canWrite(Note note, int timeTop, int timeBottom) => sections
      .canBeWritten(note: note, timeTop: timeTop, timeBottom: timeBottom);

  @override
  OldSection readOldSection(Section section) {
    if (!_fitsRust(section) ||
        section.bpm < 0 ||
        section.bpm > _largestTwoBytes) {
      throw ArgumentError.value(section, 'section', 'Numbers too large');
    }
    return sections.readOldSection(section: section);
  }

  /// Larger numbers would be cut to a byte on their way to Rust.
  static bool _fitsRust(Section section) {
    final ratio = section.polyrhythm;
    return [
      section.timeTop,
      section.timeBottom,
      if (ratio != null) ...[ratio.main, ratio.secondary],
      for (final note in section.notes) ?note.tuplet,
    ].every((number) => number >= 0 && number <= _largestByte);
  }

  @override
  List<Subdivision> subdivisionsIn(int timeTop, int timeBottom) =>
      sections.subdivisionsIn(timeTop: timeTop, timeBottom: timeBottom);

  @override
  Bar barOf(Section section) => sections.barOf(section: section);

  @override
  void openBeatWindow() => api.openBeatWindow();

  @override
  void closeBeatWindow() => api.closeBeatWindow();

  @override
  void changeLook({
    required int accentRgb,
    required int visualSyncMs,
    required BeatStyle style,
    required BeatStyle polyrhythmStyle,
  }) => api.changeLook(
    accentRgb: accentRgb,
    visualSyncMs: visualSyncMs,
    style: style,
    polyrhythmStyle: polyrhythmStyle,
  );

  @override
  void keepBeatWindowOnTop(bool isOnTop) =>
      api.keepBeatWindowOnTop(isOnTop: isOnTop);

  /// One stream of each from Rust, shared by everyone who listens. Rust only learns that Dart
  /// stopped listening when it next sends something, and then complains that it cannot. So these
  /// are listened to until [close] ends them.
  late final _beats = api.watchBeats().asBroadcastStream();
  late final _statuses = api.watchStatus().asBroadcastStream()
    ..listen((status) => _lastStatus = status);
  Status? _lastStatus;

  @override
  Stream<Beat> watchBeats() => _beats;

  @override
  Stream<Status> watchStatus() {
    final statuses = _statuses;
    late final StreamSubscription<Status> following;
    final controller = StreamController<Status>();
    controller
      ..onListen = () {
        if (_lastStatus case final status?) controller.add(status);
        following = statuses.listen(
          controller.add,
          onDone: () => unawaited(controller.close()),
        );
      }
      ..onCancel = () => following.cancel();
    return controller.stream;
  }

  @override
  int nowUs() => api.nowUs();

  @override
  Future<void> close() => api.closePlayer();
}
