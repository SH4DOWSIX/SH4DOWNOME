import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'library.dart';
import 'piece.dart';
import 'piece_editor.dart';

/// Lives as long as the screen that watches it, and can undo everything since then.
final rhythmEditorProvider = Provider.autoDispose<RhythmEditor>(RhythmEditor._);

/// Changes the rhythm of the chosen section. Every change is heard straight away.
class RhythmEditor {
  RhythmEditor._(this._ref) : _before = _ref.read(pieceProvider).section;

  final Ref _ref;
  final Section _before;

  /// The last notes in simple and in compound time, as those of one do not fit the other. Going
  /// from 5/8 to 7/8 passes 6/8, and should not lose them.
  final _notes = <bool, ({List<Note> notes, bool isCustom})>{};

  Engine get _engine => _ref.read(engineProvider);
  Section get _section => _ref.read(pieceProvider).section;

  /// Takes the accents away, as they were chosen for other beats.
  void changeTime(int top, int bottom) {
    final section = _section;
    if (top == section.timeTop && bottom == section.timeBottom) return;
    final wasCompound = _engine.isCompound(section.timeTop, section.timeBottom);
    final isCompound = _engine.isCompound(top, bottom);
    _notes[wasCompound] = (notes: section.notes, isCustom: section.isCustom);
    final next = _notes[isCompound];
    _change(
      section.copyWith(
        timeTop: top,
        timeBottom: bottom,
        accents: List.filled(top, false),
        notes: next?.notes ?? _engine.subdivisionsIn(top, bottom).first.notes,
        isCustom: next?.isCustom ?? false,
      ),
    );
  }

  /// Plays these notes on every beat, also when a polyrhythm took their place before.
  void useSubdivision(List<Note> notes) => _useNotes(notes, isCustom: false);

  void usePattern(SavedPattern pattern) =>
      _useNotes(pattern.notes, isCustom: true);

  void _useNotes(List<Note> notes, {required bool isCustom}) => _change(
    _section.copyWith(notes: notes, isCustom: isCustom).withPolyrhythm(null),
  );

  void switchPolyrhythm() =>
      _ref.read(pieceProvider.notifier).switchPolyrhythm();

  /// Switches it on, if it was not.
  void changePolyrhythm(Polyrhythm ratio) {
    _ref.read(lastPolyrhythmProvider.notifier).remember(ratio);
    _change(_section.withPolyrhythm(ratio));
  }

  void switchAccent(int beat) {
    final accents = _section.accents;
    _ref.read(pieceProvider.notifier).changeAccents([
      for (var index = 0; index < max(accents.length, beat + 1); index++)
        (index < accents.length && accents[index]) != (index == beat),
    ]);
  }

  /// Silences a note of the subdivision on every beat, or has it play again.
  void switchRest(int note) {
    final notes = [..._section.notes];
    final Note(:value, :isDotted, :tuplet, :stroke) = notes[note];
    notes[note] = Note(
      value: value,
      isDotted: isDotted,
      tuplet: tuplet,
      stroke: stroke == Stroke.rest ? Stroke.normal : Stroke.rest,
    );
    _change(_section.copyWith(notes: notes));
  }

  /// The tempo is not part of the rhythm, and stays.
  void undo() {
    if (identical(_section.accents, _before.accents) &&
        identical(_section.notes, _before.notes) &&
        _section.polyrhythm == _before.polyrhythm) {
      return;
    }
    _change(_before.copyWith(label: _section.label, bpm: _section.bpm));
  }

  void _change(Section section) =>
      _ref.read(pieceProvider.notifier).changeRhythm(section);
}
