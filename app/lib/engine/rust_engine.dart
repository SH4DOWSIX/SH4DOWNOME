import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;

import 'engine.dart';
import 'generated/api.dart' as api;
import 'generated/frb_generated.dart';
import 'generated/section.dart' as sections;

/// The real engine. Only the main window has a player. The Beat Window is told what happens.
class RustEngine implements Engine {
  RustEngine._();

  static const _library = 'sh4downome_bridge.dll';

  static Future<RustEngine> load({String library = _library}) async {
    await RustLib.init(externalLibrary: ExternalLibrary.open(library));
    return RustEngine._();
  }

  /// Gets ready to play this section. For the main window.
  void open({required Section section, required int volumePercent}) =>
      api.openPlayer(section: section, volumePercent: volumePercent);

  /// Has the main window tell this one what happens. For the Beat Window.
  void followMainWindow() => api.followMainWindow();

  @override
  void start(Practice practice) => api.start(practice: practice);

  @override
  void stop() => api.stop();

  @override
  void changeTempo(int bpm) => api.changeTempo(bpm: bpm);

  @override
  void changeSection(Section section) => api.changeSection(section: section);

  @override
  void changeVolume(int percent) => api.changeVolume(percent: percent);

  @override
  Bar barOf(Section section) => sections.barOf(section: section);

  @override
  void openBeatWindow() => api.openBeatWindow();

  @override
  void closeBeatWindow() => api.closeBeatWindow();

  @override
  void keepBeatWindowOnTop(bool isOnTop) =>
      api.keepBeatWindowOnTop(isOnTop: isOnTop);

  @override
  Stream<Beat> watchBeats() => api.watchBeats();

  @override
  Stream<Status> watchStatus() => api.watchStatus();

  @override
  int nowUs() => api.nowUs();

  @override
  Future<void> close() => api.closePlayer();
}
