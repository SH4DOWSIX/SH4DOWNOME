import 'dart:math';

import '../../engine/engine.dart';

/// What the dial shows for a bar, as shares of a full turn from 0 to 1. One bar is one turn.
class DialMarks {
  DialMarks(this.section, this.bar);

  final Section section;
  final Bar bar;

  /// As close as two positions can be that are meant to be the same.
  static const _same = 1e-6;
  static const _mostGraduations = 64;

  /// Notes between beats, up to sixteen in one beat.
  static const _finestGrid = 16;

  /// How many parts the outer ring has. The last one of a custom pattern can be short.
  late final int beats = max(1, (bar.length - _same).ceil());

  bool get isPolyrhythm => bar.mainPulses.isNotEmpty;

  double turnAt(double position) => position / bar.length;

  /// Where a part of the ring starts. For [beats], where the last one ends.
  double beatStart(int beat) => min(1, turnAt(beat.toDouble()));

  /// Custom patterns have their accents on the notes instead.
  bool isBeatAccented(int beat) =>
      !section.isCustom &&
      beat < section.accents.length &&
      section.accents[beat];

  bool isOnBeat(BarNote note) => _isWhole(note.position);

  /// The part of the ring that a position is in.
  int beatAt(double position) => (position + _same).floor().clamp(0, beats - 1);

  /// The note that is playing at a position.
  int noteAt(double position) => max(
    0,
    bar.notes.lastIndexWhere((note) => note.position <= position + _same),
  );

  /// Of these clicks of a polyrhythm, the one heard last when [note] is heard.
  int? heardPulse(List<double> pulses, int note) {
    final now = bar.notes.elementAtOrNull(note)?.position;
    if (now == null) return null;
    final index = pulses.lastIndexWhere((pulse) => pulse <= now + _same);
    return index < 0 ? null : index;
  }

  /// Fine marks between the notes, spread so that every note is on one of them.
  late final List<double> graduations = _graduations();

  List<double> _graduations() {
    if (section.isCustom || isPolyrhythm) return const [];
    var grid = 1;
    while (!bar.notes.every((note) => _isWhole(note.position * grid))) {
      if (++grid > _finestGrid) return const [];
    }
    final perBeat = _mostGraduations ~/ beats ~/ grid * grid;
    return [
      for (var mark = 0; mark < perBeat * beats; mark++)
        if (!_hasNoteAt(mark / perBeat)) mark / (perBeat * beats),
    ];
  }

  bool _hasNoteAt(double position) =>
      bar.notes.any((note) => (note.position - position).abs() < _same);

  static bool _isWhole(double number) =>
      (number - number.roundToDouble()).abs() < _same;
}
