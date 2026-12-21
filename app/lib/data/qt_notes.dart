import '../engine/engine.dart';

/// The notes of a pattern in a file of the Qt app. Files from before there were patterns have one
/// click for every beat instead.
List<Note> readQtNotes(Object? pattern, {required bool isCompound}) {
  if (pattern case {'pulses': final List<Object?> pulses}) {
    return [
      for (final pulse in pulses)
        if (pulse is Map<String, Object?>) _note(pulse, isCompound: isCompound),
    ];
  }
  return [
    _Written(NoteValue.quarter, isDotted: isCompound).note(Stroke.normal),
  ];
}

/// Undoes a mistake of the Qt app, or null if these notes cannot come from it.
///
/// Up to version 2, note lengths were saved as shares of the beat. In 6/8 a beat is a dotted
/// quarter, but version 3 took it for a quarter when it turned those shares into notes. So all of
/// them became a third shorter than they were, and no longer fill the beat.
List<Note>? repairCompoundNotes(List<Note> notes) {
  final repaired = [
    for (final note in notes)
      ?_shortened[(note.value, note.isDotted, note.tuplet)]?.note(note.stroke),
  ];
  return repaired.length == notes.length ? repaired : null;
}

/// What version 3 made of each note, and what the note was.
const _shortened = {
  (NoteValue.quarter, false, null): _Written.dotted(NoteValue.quarter),
  (NoteValue.eighth, false, null): _Written.dotted(NoteValue.eighth),
  (NoteValue.quarter, false, 3): _Written(NoteValue.quarter),
  (NoteValue.eighth, false, 3): _Written(NoteValue.eighth),
  (NoteValue.sixteenth, false, 3): _Written(NoteValue.sixteenth),
};

Note _note(Map<String, Object?> json, {required bool isCompound}) {
  final written =
      _named[json['noteValue']] ??
      switch (json['duration']) {
        final num beats => _nearest(beats, isCompound: isCompound),
        // What the Qt app takes for a name it does not know.
        _ => const _Written(NoteValue.quarter),
      };
  return written.note(
    json['isRest'] == true
        ? Stroke.rest
        : json['accent'] == true
        ? Stroke.accent
        : Stroke.normal,
  );
}

/// The note closest to a length in beats, as versions up to 2 saved it.
_Written _nearest(num beats, {required bool isCompound}) {
  final beat = isCompound ? 3 / 8 : 1 / 4;
  final lengths = {
    ..._lengths,
    const _Written.tuplet(NoteValue.sixteenth, 5): beat / 5,
    const _Written.tuplet(NoteValue.sixteenth, 7): beat / 7,
  };
  double distance(double length) => (length - beats * beat).abs();
  return lengths.entries
      .reduce((a, b) => distance(b.value) < distance(a.value) ? b : a)
      .key;
}

/// A note as it is written, before it is known how it is played.
class _Written {
  const _Written(this.value, {this.isDotted = false}) : tuplet = null;
  const _Written.dotted(this.value) : isDotted = true, tuplet = null;
  const _Written.tuplet(this.value, int this.tuplet) : isDotted = false;

  final NoteValue value;
  final bool isDotted;
  final int? tuplet;

  Note note(Stroke stroke) =>
      Note(value: value, isDotted: isDotted, tuplet: tuplet, stroke: stroke);
}

/// As shares of a whole note.
const _lengths = {
  _Written(NoteValue.whole): 1.0,
  _Written.dotted(NoteValue.half): 3 / 4,
  _Written(NoteValue.half): 1 / 2,
  _Written.dotted(NoteValue.quarter): 3 / 8,
  _Written(NoteValue.quarter): 1 / 4,
  _Written.dotted(NoteValue.eighth): 3 / 16,
  _Written.tuplet(NoteValue.quarter, 3): 1 / 6,
  _Written(NoteValue.eighth): 1 / 8,
  _Written.dotted(NoteValue.sixteenth): 3 / 32,
  _Written.tuplet(NoteValue.eighth, 3): 1 / 12,
  _Written(NoteValue.sixteenth): 1 / 16,
  _Written.tuplet(NoteValue.sixteenth, 3): 1 / 24,
  _Written(NoteValue.thirtySecond): 1 / 32,
  _Written(NoteValue.sixtyFourth): 1 / 64,
};

/// The names in `src/subdivisionpattern.cpp`. A duplet and a quadruplet without a note value are
/// written as eighths, as is usual.
const _named = {
  'Whole': _Written(NoteValue.whole),
  'Half': _Written(NoteValue.half),
  'DottedHalf': _Written.dotted(NoteValue.half),
  'Quarter': _Written(NoteValue.quarter),
  'DottedQuarter': _Written.dotted(NoteValue.quarter),
  'Eighth': _Written(NoteValue.eighth),
  'DottedEighth': _Written.dotted(NoteValue.eighth),
  'Sixteenth': _Written(NoteValue.sixteenth),
  'DottedSixteenth': _Written.dotted(NoteValue.sixteenth),
  'ThirtySecond': _Written(NoteValue.thirtySecond),
  'SixtyFourth': _Written(NoteValue.sixtyFourth),
  'QuintupletNote': _Written.tuplet(NoteValue.sixteenth, 5),
  'SeptupletNote': _Written.tuplet(NoteValue.sixteenth, 7),
  'DupletNote': _Written.tuplet(NoteValue.eighth, 2),
  'QuartupletNote': _Written.tuplet(NoteValue.eighth, 4),
  'DupletQuarter': _Written.tuplet(NoteValue.quarter, 2),
  'DupletEighth': _Written.tuplet(NoteValue.eighth, 2),
  'DupletSixteenth': _Written.tuplet(NoteValue.sixteenth, 2),
  'TripletQuarter': _Written.tuplet(NoteValue.quarter, 3),
  'TripletEighth': _Written.tuplet(NoteValue.eighth, 3),
  'TripletSixteenth': _Written.tuplet(NoteValue.sixteenth, 3),
  'TripletThirtySecond': _Written.tuplet(NoteValue.thirtySecond, 3),
  'QuadrupletQuarter': _Written.tuplet(NoteValue.quarter, 4),
  'QuadrupletEighth': _Written.tuplet(NoteValue.eighth, 4),
  'QuadrupletSixteenth': _Written.tuplet(NoteValue.sixteenth, 4),
  'QuintupletQuarter': _Written.tuplet(NoteValue.quarter, 5),
  'QuintupletEighth': _Written.tuplet(NoteValue.eighth, 5),
  'QuintupletSixteenth': _Written.tuplet(NoteValue.sixteenth, 5),
  'SextupletQuarter': _Written.tuplet(NoteValue.quarter, 6),
  'SextupletEighth': _Written.tuplet(NoteValue.eighth, 6),
  'SextupletSixteenth': _Written.tuplet(NoteValue.sixteenth, 6),
  'SeptupletQuarter': _Written.tuplet(NoteValue.quarter, 7),
  'SeptupletEighth': _Written.tuplet(NoteValue.eighth, 7),
  'SeptupletSixteenth': _Written.tuplet(NoteValue.sixteenth, 7),
  'OctupletEighth': _Written.tuplet(NoteValue.eighth, 8),
  'OctupletSixteenth': _Written.tuplet(NoteValue.sixteenth, 8),
  'NonupletEighth': _Written.tuplet(NoteValue.eighth, 9),
  'NonupletSixteenth': _Written.tuplet(NoteValue.sixteenth, 9),
};
