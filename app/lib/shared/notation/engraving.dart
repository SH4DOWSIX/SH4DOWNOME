import 'dart:ui';

import '../../engine/engine.dart';
import 'glyph.dart';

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

  /// The distance between two lines of a staff. The proportions below are LilyPond's.
  static const space = 6.0;
  static const headY = 34.0;

  /// The top of a stem that has a beam, or at most two flags.
  static const stemTop = headY - 3.5 * space;
  static const stemWidth = 0.13 * space;
  static const beamHeight = 0.48 * space;

  /// Where a stem meets its head: just above the middle, at its right edge.
  static const stemBottom = headY - 0.15 * space;
  static const _firstHead = 9.0;
  static const _step = 16.0;
  static const _roomForDot = 5.0;
  static const _roomAfterLast = 13.0;
  static const _betweenBeams = 0.75 * space;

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

  /// The left side of a note's stem, which ends at the right edge of its head.
  double stemX(int note) =>
      _heads[note] + headWidth(notes[note].value) / 2 - stemWidth;

  /// The top of a note's stem. Without a beam, the flags of 32nds and 64ths need a longer one to
  /// clear the head.
  double stemTopOf(int note) => isBeamed(note)
      ? stemTop
      : switch (notes[note].value) {
          NoteValue.thirtySecond => headY - 4.25 * space,
          NoteValue.sixtyFourth => headY - 5 * space,
          _ => stemTop,
        };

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

/// The head of a note of this value.
Glyph headOf(NoteValue value) => switch (value) {
  NoteValue.whole => Glyph.wholeHead,
  NoteValue.half => Glyph.halfHead,
  _ => Glyph.filledHead,
};

/// How wide the head of a note of this value is.
double headWidth(NoteValue value) =>
    headOf(value).path.getBounds().width * glyphScale;

/// The size of a glyph's units, written at [Engraving.space].
const glyphScale = Engraving.space / Glyph.unitsPerSpace;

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
