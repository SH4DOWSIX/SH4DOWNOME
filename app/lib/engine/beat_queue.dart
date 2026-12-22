import 'dart:async';
import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'engine.dart';

/// Every beat the engine reports, from when the app starts. Whatever draws the beat reads it here,
/// so that something shown only while playing, such as the bar on the Stop button, does not miss
/// the first beat: that is reported at once, and can come before the status that says playback
/// started.
final beatQueueProvider = Provider<BeatQueue>((ref) {
  final engine = ref.watch(engineProvider);
  final queue = BeatQueue();
  final beats = engine.watchBeats().listen(queue.add);
  ref
    ..onDispose(() => unawaited(beats.cancel()))
    ..listen(
      statusProvider.select((status) => status.value?.isPlaying ?? false),
      (_, isPlaying) =>
          isPlaying ? queue.startAt(engine.nowUs()) : queue.clear(),
    );
  return queue;
});

/// Holds beats that were reported in advance, until they are heard.
class BeatQueue {
  final _upcoming = Queue<Beat>();
  Beat? _latest;

  void add(Beat beat) => _upcoming.add(beat);

  /// The beat that can be heard at this moment. Beats that were missed are skipped.
  Beat? at(int nowUs) {
    while (_upcoming.isNotEmpty && _upcoming.first.heardAtUs <= nowUs) {
      _latest = _upcoming.removeFirst();
    }
    return _latest;
  }

  /// Playback started at this moment. Beats heard before it are of an earlier start, and those
  /// reported after the stop may still be here. Beats of this start are all heard later.
  void startAt(int nowUs) {
    _upcoming.removeWhere((beat) => beat.heardAtUs < nowUs);
    _latest = null;
  }

  void clear() {
    _upcoming.clear();
    _latest = null;
  }
}
