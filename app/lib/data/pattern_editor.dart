import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'library.dart';
import 'library_editor.dart';
import 'names.dart';
import 'pattern_draft.dart';
import 'piece.dart';
import 'piece_editor.dart';
import 'playback_controls.dart';

/// Lives as long as the pattern editor. The argument is the place of the saved pattern to change,
/// or null for a new one.
final patternEditorProvider = NotifierProvider.autoDispose
    .family<PatternEditor, PatternDraft, int?>(PatternEditor.new);

/// Writes a custom pattern. While the editor is open, the chosen section plays the pattern as it is
/// written, so each change is heard the next time the pattern starts.
class PatternEditor extends Notifier<PatternDraft> {
  PatternEditor(this.index);

  /// What a new pattern is called, as in the Qt app.
  static const newName = 'Custom Pattern';

  /// The place of the saved pattern being changed, or null for a new one.
  final int? index;

  /// As it was when the editor opened, for Close.
  late Section _before;

  /// In the time signature of the section it is heard in.
  bool Function(Note) get _canWrite {
    final engine = ref.read(engineProvider);
    final section = ref.read(pieceProvider).section;
    return (note) => engine.canWrite(note, section.timeTop, section.timeBottom);
  }

  @override
  PatternDraft build() {
    _before = ref.read(pieceProvider).section;
    if (index case final index?) {
      final pattern = ref.read(libraryProvider).patterns[index];
      return PatternDraft(name: pattern.name, notes: pattern.notes);
    }
    final taken = takenNames;
    return PatternDraft(
      name: taken.contains(newName) ? freeName(newName, taken) : newName,
    );
  }

  /// The names of the other patterns, which this one cannot have.
  Set<String> get takenNames {
    final library = ref.read(libraryProvider);
    return switch (index) {
      final index? => library.patternNames.difference({
        library.patterns[index].name,
      }),
      null => library.patternNames,
    };
  }

  /// The name has to be free.
  void rename(String name) => state = state.rename(name);

  void select(int note) => state = state.select(note);

  void deselect() => state = state.deselect();

  void changeValue(NoteValue value) =>
      _change(state.chosen.withValue(value, _canWrite));

  void switchRest() => _change(state.chosen.switchRest());

  void switchDot() {
    if (state.chosen.canBeDotted(_canWrite)) _change(state.chosen.switchDot());
  }

  void switchAccent() {
    if (state.chosen.canBeAccented) _change(state.chosen.switchAccent());
  }

  /// Null takes the note out of its tuplet.
  void changeTuplet(int? number) {
    if (number == null || state.chosen.canBeInTuplet(number, _canWrite)) {
      _change(state.chosen.withTuplet(number));
    }
  }

  void add() => _write(state.add());

  /// After the selected note, or at the end.
  void addAll(List<Note> notes) => _write(state.addAll(notes));

  void insertAfter() => _write(state.insertAfter());

  void remove() => _write(state.remove());

  void clear() => _write(state.clear());

  void undo() => _write(state.undo());

  /// Puts back what the section played when the editor opened.
  void cancel() {
    final section = ref.read(pieceProvider).section;
    if (section.isCustom == _before.isCustom &&
        listEquals(section.notes, _before.notes) &&
        section.polyrhythm == _before.polyrhythm) {
      return;
    }
    ref
        .read(pieceProvider.notifier)
        .changeRhythm(_before.copyWith(label: section.label, bpm: section.bpm));
  }

  /// Keeps the pattern, which the chosen section goes on playing. An empty one cannot be kept.
  void save() {
    if (state.notes.isEmpty) return;
    ref
        .read(libraryProvider.notifier)
        .savePattern(
          SavedPattern(name: state.name, notes: state.notes),
          index: index,
        );
  }

  void _change(Note note) => _write(state.change(note));

  void _write(PatternDraft draft) {
    final isChanged = !identical(draft.notes, state.notes);
    state = draft;
    if (isChanged) _play(draft.notes);
  }

  /// Without notes there is nothing to play.
  void _play(List<Note> notes) {
    if (notes.isEmpty) {
      ref.read(playbackControlsProvider).stop();
      return;
    }
    final section = ref.read(pieceProvider).section;
    ref
        .read(pieceProvider.notifier)
        .changeRhythm(
          section.copyWith(notes: notes, isCustom: true).withPolyrhythm(null),
        );
  }
}
