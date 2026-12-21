import '../engine/engine.dart';

/// What a new piece starts with: quarter notes in 4/4, with the first beat accented.
const firstSection = Section(
  label: 'Section 1',
  bpm: 120,
  timeTop: 4,
  timeBottom: 4,
  accents: [true, false, false, false],
  notes: [
    Note(value: NoteValue.quarter, isDotted: false, stroke: Stroke.normal),
  ],
  isCustom: false,
);
