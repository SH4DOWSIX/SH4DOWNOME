import 'dart:math';

import '../engine/engine.dart';
import 'dial/dial_marks.dart';

/// Where playback is in the bar that can be heard right now.
class Playhead {
  Playhead._({
    required this.section,
    required this.bar,
    required this.beat,
    required this.beatOfBar,
    required this.note,
  });

  /// [heard] is the latest beat that was heard, and belongs to [section].
  factory Playhead.at(
    int nowUs, {
    required Beat heard,
    required Section section,
    required Bar bar,
  }) {
    final marks = DialMarks(section, bar);
    if (heard.isCountIn) {
      final position = heard.note % bar.length;
      return Playhead._(
        section: section,
        bar: bar,
        beat: heard,
        beatOfBar: marks.beatAt(position),
        note: marks.noteAt(position),
      );
    }
    // Beats go on during long notes and between the clicks of a polyrhythm.
    final note = min(heard.note, bar.notes.length - 1);
    final beatsSince =
        max(0, nowUs - heard.heardAtUs) * heard.bpm / _usPerMinute;
    return Playhead._(
      section: section,
      bar: bar,
      beat: heard,
      beatOfBar: marks.beatAt(bar.notes[note].position + beatsSince),
      note: note,
    );
  }

  static const _usPerMinute = 60000000;

  /// The section that is heard. Another one may have been chosen already.
  final Section section;
  final Bar bar;
  final Beat beat;

  /// Which part of the dial's outer ring is lit.
  final int beatOfBar;

  /// Which note of [bar] is lit.
  final int note;

  /// Whether it would be drawn in the same way.
  bool looksLike(Playhead? other) =>
      other != null &&
      identical(other.bar, bar) &&
      other.beat == beat &&
      other.beatOfBar == beatOfBar;
}

/// The tempo to show: the section's own, or while the speed trainer has a tempo of its own, the one
/// that is heard.
int tempoShown(
  Section section,
  Playhead? playhead, {
  required bool hasTrainerTempo,
}) => hasTrainerTempo ? playhead?.beat.bpm ?? section.bpm : section.bpm;

/// Where playback is, in words: the beat of the count-in, or the bar. Bars are counted in groups,
/// as in the Qt app: up to each step of the speed trainer while it is on, otherwise as many as the
/// time signature's top number, from where this rhythm started.
///
/// The second beat of a count-in in 3/4 gives "Count 2 of 3". The sixth bar of 4/4 gives
/// "Bar 2 of 4".
String countShown(Playhead playhead, {required int? barsPerStep}) {
  final beat = playhead.beat;
  if (beat.isCountIn) {
    return 'Count ${beat.note + 1} of ${playhead.bar.beatsPerBar}';
  }
  final (bar, group) = switch (barsPerStep) {
    final barsPerStep? => (beat.bar, barsPerStep),
    null => (beat.rhythmBar, playhead.section.timeTop),
  };
  return 'Bar ${bar % group + 1} of $group';
}
