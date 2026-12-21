import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;

import 'engine.dart';
import 'generated/api.dart' as api;
import 'generated/frb_generated.dart';

/// The real engine. All windows of the app share one player.
class RustEngine implements Engine {
  RustEngine._();

  static const _library = 'sh4downome_bridge.dll';

  /// Has to be done once in every window.
  static Future<RustEngine> load({String library = _library}) async {
    await RustLib.init(externalLibrary: ExternalLibrary.open(library));
    return RustEngine._();
  }

  /// Gets ready to play quarter notes. Only for the window that owns the player.
  void open({
    required int bpm,
    required int beatsPerBar,
    required int volumePercent,
  }) => api.openPlayer(
    bpm: bpm,
    beatsPerBar: beatsPerBar,
    volumePercent: volumePercent,
  );

  @override
  void start() => api.start();

  @override
  void stop() => api.stop();

  @override
  void changeTempo(int bpm) => api.changeTempo(bpm: bpm);

  @override
  Stream<Beat> watchBeats() => api.watchBeats();

  @override
  Stream<Status> watchStatus() => api.watchStatus();

  @override
  int nowUs() => api.nowUs();

  @override
  Future<void> close() => api.closePlayer();
}
