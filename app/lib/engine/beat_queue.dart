import 'dart:collection';

import 'engine.dart';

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

  void clear() {
    _upcoming.clear();
    _latest = null;
  }
}
