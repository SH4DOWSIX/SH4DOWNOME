import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;

import 'engine.dart';
import 'generated/api.dart' as api;
import 'generated/frb_generated.dart';

/// The real engine. Only the main window has a player. The Beat Window is told what happens.
class RustEngine implements Engine {
  RustEngine._();

  static const _library = 'sh4downome_bridge.dll';

  static Future<RustEngine> load({String library = _library}) async {
    await RustLib.init(externalLibrary: ExternalLibrary.open(library));
    return RustEngine._();
  }

  /// Gets ready to play quarter notes. For the main window.
  void open({
    required int bpm,
    required int beatsPerBar,
    required int volumePercent,
  }) => api.openPlayer(
    bpm: bpm,
    beatsPerBar: beatsPerBar,
    volumePercent: volumePercent,
  );

  /// Has the main window tell this one what happens. For the Beat Window.
  void followMainWindow() => api.followMainWindow();

  @override
  void start() => api.start();

  @override
  void stop() => api.stop();

  @override
  void changeTempo(int bpm) => api.changeTempo(bpm: bpm);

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
