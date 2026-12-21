import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';

const firstVolumePercent = 90;

/// From 0 to 100.
final volumeProvider = NotifierProvider<VolumeEditor, int>(VolumeEditor.new);

class VolumeEditor extends Notifier<int> {
  @override
  int build() => firstVolumePercent;

  void change(int percent) {
    state = percent;
    ref.read(engineProvider).changeVolume(percent);
  }
}
