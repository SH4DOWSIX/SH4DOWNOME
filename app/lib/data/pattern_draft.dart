import 'dart:math';

import '../engine/engine.dart';

/// A custom pattern while it is written. It never changes: edits give a new one.
class PatternDraft {
  const PatternDraft({
    required this.name,
    this.notes = const [],
    this.selected,
    this.next = firstNext,
    this.history = const [],
  });

  /// What Add adds when the editor opens.
  static const firstNext = Note(
    value: NoteValue.eighth,
    isDotted: false,
    stroke: Stroke.normal,
  );

  /// Undo goes back this many changes at most.
  static const mostUndos = 50;

  final String name;
  final List<Note> notes;

  /// The place in [notes] of the note being changed. Without one, changes are to [next].
  final int? selected;

  /// The note that Add adds.
  final Note next;

  /// The notes before each change, the latest last.
  final List<List<Note>> history;

  /// The note that the choices below the music change.
  Note get chosen => switch (selected) {
    final index? => notes[index],
    null => next,
  };

  bool get canUndo => history.isNotEmpty;

  PatternDraft rename(String name) => _copy(name: name);

  /// Pressing the selected note again lets it go.
  PatternDraft select(int note) =>
      _copy(selected: note == selected ? null : note);

  PatternDraft deselect() => _copy(selected: null);

  /// Puts this in place of [chosen].
  PatternDraft change(Note note) => switch (selected) {
    final index? => _write([...notes]..[index] = note, selected: index),
    null => _copy(next: note),
  };

  PatternDraft add() => _write([...notes, next], selected: null);

  /// After the selected note, which they take the place of, or at the end.
  PatternDraft addAll(List<Note> more) {
    final at = (selected ?? notes.length - 1) + 1;
    return _write([
      ...notes.take(at),
      ...more,
      ...notes.skip(at),
    ], selected: selected == null ? null : at + more.length - 1);
  }

  /// A copy of the selected note after it, to be changed next.
  PatternDraft insertAfter() => addAll([chosen]);

  PatternDraft remove() =>
      _write([...notes]..removeAt(selected!), selected: null);

  PatternDraft clear() =>
      notes.isEmpty ? this : _write(const [], selected: null);

  PatternDraft undo() => canUndo
      ? PatternDraft(
          name: name,
          notes: history.last,
          next: next,
          history: history.sublist(0, history.length - 1),
        )
      : this;

  PatternDraft _write(List<Note> notes, {required int? selected}) =>
      PatternDraft(
        name: name,
        notes: notes,
        selected: selected,
        next: next,
        history: [
          ...history.skip(max(0, history.length + 1 - mostUndos)),
          this.notes,
        ],
      );

  PatternDraft _copy({String? name, Object? selected = _same, Note? next}) =>
      PatternDraft(
        name: name ?? this.name,
        notes: notes,
        selected: identical(selected, _same) ? this.selected : selected as int?,
        next: next ?? this.next,
        history: history,
      );
}

const _same = Object();

/// The changes that the choices below the music make to a note. Only notes that the engine can
/// write are made: a dot or tuplet that does not fit the new note value is taken away.
extension NoteChoices on Note {
  /// An accent stays where it can.
  Note withValue(NoteValue value, bool Function(Note) canWrite) =>
      _fitted(_with(value: value), canWrite);

  Note switchRest() =>
      _with(stroke: stroke == Stroke.rest ? Stroke.normal : Stroke.rest);

  Note switchAccent() =>
      _with(stroke: stroke == Stroke.accent ? Stroke.normal : Stroke.accent);

  /// A dotted note is in no tuplet.
  Note switchDot() =>
      Note(value: value, isDotted: !isDotted, tuplet: null, stroke: stroke);

  /// Null takes it out of its tuplet. A note in a tuplet has no dot.
  Note withTuplet(int? number) =>
      Note(value: value, isDotted: false, tuplet: number, stroke: stroke);

  bool get canBeAccented => stroke != Stroke.rest;

  bool canBeDotted(bool Function(Note) canWrite) =>
      canWrite(Note(value: value, isDotted: true, stroke: stroke));

  bool canBeInTuplet(int number, bool Function(Note) canWrite) =>
      canWrite(withTuplet(number));

  Note _with({NoteValue? value, Stroke? stroke}) => Note(
    value: value ?? this.value,
    isDotted: isDotted,
    tuplet: tuplet,
    stroke: stroke ?? this.stroke,
  );

  /// A note has a dot or a tuplet, never both, so without them it can always be written.
  static Note _fitted(Note note, bool Function(Note) canWrite) =>
      canWrite(note) ? note : note.withTuplet(null);
}
