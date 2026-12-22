import '../engine/engine.dart';

/// The written note that lasts one beat, as the engine counts it: the note of the bottom number,
/// such as a half note in 2/2, or in compound time the dotted note of three of them, such as a
/// dotted quarter in 6/8. The tempo counts this note.
Note beatNoteOf(Engine engine, int timeTop, int timeBottom) {
  final isCompound = engine.isCompound(timeTop, timeBottom);
  final value = switch ((isCompound, timeBottom)) {
    (false, 2) => NoteValue.half,
    (false, 4) => NoteValue.quarter,
    (false, 8) => NoteValue.eighth,
    (false, _) => NoteValue.sixteenth,
    (true, 2) => NoteValue.whole,
    (true, 4) => NoteValue.half,
    (true, 8) => NoteValue.quarter,
    (true, _) => NoteValue.eighth,
  };
  return Note(value: value, isDotted: isCompound, stroke: Stroke.normal);
}
