import 'dart:ui';

import '../../engine/engine.dart';

/// Where everything goes when the notes of one beat are written as music: heads, stems, beams and
/// tuplet numbers.
///
/// Measured in the units of the designs, where the writing is [height] high.
class Engraving {
  Engraving(this.notes) {
    var x = _firstHead;
    for (final note in notes) {
      _heads.add(x);
      x += note.isDotted ? _step + _roomForDot : _step;
    }
    width = x - _step + _roomAfterLast;
    for (final group in _groupsOf(notes, _canBeBeamed)) {
      if (group.length > 1) _beam(group);
    }
    for (final group in _groupsOf(notes, (note) => note.tuplet != null)) {
      _number(group);
    }
  }

  static const height = 40.0;
  static const headY = 34.0;
  static const stemTop = 13.0;
  static const stemWidth = 1.7;
  static const beamHeight = 3.0;
  static const _firstHead = 9.0;
  static const _step = 16.0;
  static const _roomForDot = 5.0;
  static const _roomAfterLast = 13.0;
  static const _headToStem = 3.2;
  static const _betweenBeams = 5.0;

  /// A beam that belongs to one note only, as for the 16th after a dotted eighth.
  static const _shortBeam = 8.0;

  final List<Note> notes;
  late final double width;
  final _heads = <double>[];
  final _beamed = <int>{};

  final beams = <Rect>[];
  final numbers = <TupletNumber>[];

  /// The middle of a note's head.
  double headX(int note) => _heads[note];

  /// The left side of a note's stem.
  double stemX(int note) => _heads[note] + _headToStem;

  /// Whether a note is under a beam, and so has no flag.
  bool isBeamed(int note) => _beamed.contains(note);

  void _beam(Iterable<int> group) {
    _beamed.addAll(group);
    final first = group.first;
    final last = group.last;
    for (var level = 0; level < _mostFlags; level++) {
      bool reaches(int note) => flagsOf(notes[note].value) > level;
      final top = stemTop + level * _betweenBeams;
      void draw(double left, double right) =>
          beams.add(Rect.fromLTRB(left, top, right, top + beamHeight));

      for (var note = first; note <= last; note++) {
        if (!reaches(note)) continue;
        final start = note;
        while (note < last && reaches(note + 1)) {
          note++;
        }
        final left = stemX(start);
        final right = stemX(note) + stemWidth;
        if (note > start) {
          draw(left, right);
        } else if (start > first) {
          draw(right - _shortBeam, right);
        } else {
          draw(left, left + _shortBeam);
        }
      }
    }
  }

  void _number(List<int> group) {
    final number = notes[group.first].tuplet!;
    numbers.add(
      TupletNumber(
        // Two triplets in one beat are written as one group of six.
        number: number == 3 && group.length == 6 ? 6 : number,
        left: stemX(group.first) + stemWidth / 2,
        right: stemX(group.last) + stemWidth / 2,
        needsBracket: !group.every(isBeamed),
      ),
    );
  }
}

/// The number over a tuplet.
class TupletNumber {
  const TupletNumber({
    required this.number,
    required this.left,
    required this.right,
    required this.needsBracket,
  });

  final int number;

  /// The first stem.
  final double left;

  /// The last stem.
  final double right;

  /// Without a beam over all of its notes, a bracket shows which ones belong to it.
  final bool needsBracket;

  double get middle => (left + right) / 2;
}

const _mostFlags = 4;

/// How many flags or beams a note has.
int flagsOf(NoteValue value) => switch (value) {
  NoteValue.whole || NoteValue.half || NoteValue.quarter => 0,
  NoteValue.eighth => 1,
  NoteValue.sixteenth => 2,
  NoteValue.thirtySecond => 3,
  NoteValue.sixtyFourth => _mostFlags,
};

bool _canBeBeamed(Note note) =>
    flagsOf(note.value) > 0 && note.stroke != Stroke.rest;

/// Runs of notes next to each other that all belong.
List<List<int>> _groupsOf(List<Note> notes, bool Function(Note) belongs) {
  final groups = <List<int>>[];
  for (final (index, note) in notes.indexed) {
    if (!belongs(note)) continue;
    if (groups.isNotEmpty && groups.last.last == index - 1) {
      groups.last.add(index);
    } else {
      groups.add([index]);
    }
  }
  return groups;
}
