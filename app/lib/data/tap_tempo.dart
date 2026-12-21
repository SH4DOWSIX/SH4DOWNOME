/// Works out a tempo from taps.
class TapTempo {
  /// After a longer gap, a tap is the first of a new tempo.
  static const longestGap = Duration(seconds: 2);
  static const _mostTaps = 9;

  final _tapsUs = <int>[];

  /// The average tempo of the last taps in BPM, once there are two.
  int? tap(int nowUs) {
    if (_tapsUs.isNotEmpty &&
        nowUs - _tapsUs.last > longestGap.inMicroseconds) {
      _tapsUs.clear();
    }
    _tapsUs.add(nowUs);
    if (_tapsUs.length > _mostTaps) _tapsUs.removeAt(0);
    final length = nowUs - _tapsUs.first;
    if (length <= 0) return null;
    final gaps = _tapsUs.length - 1;
    return (gaps * Duration.microsecondsPerMinute / length).round();
  }
}
