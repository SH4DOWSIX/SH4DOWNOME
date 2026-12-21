import 'dart:ui';

import '../../engine/engine.dart';
import 'glyph.dart';

/// Where everything goes when notes are written as music: heads, stems, beams and tuplet numbers.
///
/// Measured in the units of the designs, where the writing is [height] high.
class Engraving {
  /// The notes of one beat, side by side.
  factory Engraving(List<Note> notes) {
    final heads = <double>[];
    var x = _firstHead;
    for (final note in notes) {
      heads.add(x);
      x += note.isDotted ? _step + _roomForDot : _step;
    }
    return Engraving.placed(
      notes,
      heads: heads,
      groups: [List.generate(notes.length, (index) => index)],
      width: x - _step + _roomAfterLast,
    );
  }

  /// With each head where [heads] says. Beams and tuplet numbers never reach from one of the
  /// [groups] into the next, which are runs of notes next to each other.
  Engraving.placed(
    this.notes, {
    required this.heads,
    required List<List<int>> groups,
    required this.width,
  }) {
    for (final group in groups) {
      final beamed = _groupsOf(group, (note) => _canBeBeamed(notes[note]));
      for (final run in beamed) {
        if (run.length > 1) _beam(run);
      }
      for (final run in _groupsOf(
        group,
        (note) => notes[note].tuplet != null,
      )) {
        _number(run);
      }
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
  final double width;

  /// The middle of each note's head.
  final List<double> heads;
  final _beamed = <int>{};

  final beams = <Rect>[];
  final numbers = <TupletNumber>[];

  /// The left side of a note's stem, which ends at the right edge of its head.
  double stemX(int note) =>
      heads[note] + headWidth(notes[note].value) / 2 - stemWidth;

  /// The top of a note's stem. Without a beam, the flags of 32nds and 64ths need a longer one to
  /// clear the head.
  ///
  /// Under a beam, it ends inside the beam, so that no edge of it shows above.
  double stemTopOf(int note) => isBeamed(note)
      ? stemTop + beamHeight / 2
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
List<List<int>> _groupsOf(List<int> notes, bool Function(int) belongs) {
  final groups = <List<int>>[];
  for (final note in notes) {
    if (!belongs(note)) continue;
    if (groups.isNotEmpty && groups.last.last == note - 1) {
      groups.last.add(note);
    } else {
      groups.add([note]);
    }
  }
  return groups;
}
