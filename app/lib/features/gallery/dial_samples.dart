import '../../engine/engine.dart';

/// A dial of `docs/design/DialCases.png`, at the same moment.
class DialSample {
  const DialSample(
    this.name,
    this.section,
    this.marking, {
    this.beat = 0,
    this.note = 0,
  });

  final String name;
  final Section section;
  final String marking;
  final int beat;
  final int note;
}

final dialSamples = [
  DialSample(
    '3/4, eighth notes',
    _section(120, 3, 4, equalNotes(2, NoteValue.eighth)),
    'Allegro',
    beat: 1,
    note: 2,
  ),
  DialSample(
    '6/8, sixteenth notes',
    _section(72, 6, 8, equalNotes(6, NoteValue.sixteenth)),
    'Adagio',
    beat: 1,
    note: 7,
  ),
  DialSample(
    '5/4, eighth triplets',
    _section(
      96,
      5,
      4,
      equalNotes(3, NoteValue.eighth, tuplet: 3),
      accents: [0, 3],
    ),
    'Andante',
    beat: 2,
    note: 7,
  ),
  DialSample(
    // Four dotted-half beats of three quarters
    '12/4, quarter notes',
    _section(140, 12, 4, equalNotes(3, NoteValue.quarter), accents: [0, 2]),
    'Allegro',
    beat: 1,
    note: 4,
  ),
  DialSample(
    'Custom, 14 uneven notes over 4 beats',
    _section(88, 4, 4, _unevenNotes, isCustom: true),
    'Andante',
    beat: 1,
    note: 6,
  ),
  DialSample(
    'Custom, 64 notes over 8 beats',
    _section(60, 4, 4, _manyNotes, isCustom: true),
    'Adagio',
    beat: 2,
    note: 21,
  ),
  DialSample('Polyrhythm 5:4', _polyrhythm(5, 4), 'Andante'),
  DialSample('Polyrhythm 7:4', _polyrhythm(7, 4), 'Andante'),
];

/// The first section of the designs: four sixteenths to a beat.
final sixteenths = _section(43, 4, 4, equalNotes(4, NoteValue.sixteenth));

List<Note> equalNotes(int count, NoteValue value, {int? tuplet}) =>
    List.filled(count, written(value, tuplet: tuplet));

Note written(
  NoteValue value, {
  bool isDotted = false,
  int? tuplet,
  Stroke stroke = Stroke.normal,
}) => Note(value: value, isDotted: isDotted, tuplet: tuplet, stroke: stroke);

Section _section(
  int bpm,
  int top,
  int bottom,
  List<Note> notes, {
  List<int> accents = const [0],
  bool isCustom = false,
  Polyrhythm? polyrhythm,
}) => Section(
  label: 'Section 1',
  bpm: bpm,
  timeTop: top,
  timeBottom: bottom,
  accents: [
    for (var beat = 0; beat < _beatsInBar(top); beat++) accents.contains(beat),
  ],
  notes: notes,
  isCustom: isCustom,
  polyrhythm: polyrhythm,
);

Section _polyrhythm(int main, int secondary) => _section(
  100,
  4,
  4,
  const [],
  polyrhythm: Polyrhythm(main: main, secondary: secondary, isPerBeat: false),
);

final _unevenNotes = [
  written(NoteValue.eighth, stroke: Stroke.accent),
  written(NoteValue.sixteenth),
  written(NoteValue.sixteenth),
  written(NoteValue.sixteenth, isDotted: true, stroke: Stroke.accent),
  written(NoteValue.thirtySecond),
  written(NoteValue.sixteenth, stroke: Stroke.rest),
  written(NoteValue.sixteenth),
  written(NoteValue.eighth, stroke: Stroke.accent),
  ...equalNotes(3, NoteValue.sixteenth, tuplet: 3),
  written(NoteValue.sixteenth),
  written(NoteValue.sixteenth, stroke: Stroke.accent),
  written(NoteValue.eighth, stroke: Stroke.rest),
];

final _manyNotes = [
  for (var index = 0; index < 64; index++)
    written(
      NoteValue.thirtySecond,
      stroke: index % 6 == 0
          ? Stroke.accent
          : index % 7 == 5
          ? Stroke.rest
          : Stroke.normal,
    ),
];

/// As the engine counts them: a dotted beat of three in compound time, such as 6/8 or 12/4.
int _beatsInBar(int top) => top > 3 && top % 3 == 0 ? top ~/ 3 : top;
