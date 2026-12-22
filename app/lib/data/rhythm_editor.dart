import 'dart:math';

import 'package:flutter/foundation.dart';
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

  /// The last notes with each beat note, as those of one do not fit another. Going from 5/8 to
  /// 7/8 passes 6/8, and should not lose them.
  final _notes = <Note, ({List<Note> notes, bool isCustom})>{};

  Engine get _engine => _ref.read(engineProvider);
  Section get _section => _ref.read(pieceProvider).section;

  /// Takes the accents away, as they were chosen for other beats. The notes stay while the beat
  /// note does: from 4/4 to 3/4. With another beat note, such as from 4/4 to 2/2, it is the notes
  /// last used with that one, or the same subdivision if there is one, or one note on each beat.
  void changeTime(int top, int bottom) {
    final section = _section;
    if (top == section.timeTop && bottom == section.timeBottom) return;
    final wasBeat = _beatNote(section.timeTop, section.timeBottom);
    final beat = _beatNote(top, bottom);
    _notes[wasBeat] = (notes: section.notes, isCustom: section.isCustom);
    final next = _notes[beat] ?? _sameSubdivision(section, top, bottom);
    _change(
      section.copyWith(
        timeTop: top,
        timeBottom: bottom,
        accents: List.filled(_engine.beatsInBar(top, bottom), false),
        notes: next?.notes ?? [beat],
        isCustom: next?.isCustom ?? false,
      ),
    );
  }

  /// The same subdivision in [top]/[bottom] if there is one and both are simple time or both
  /// compound: sixteenths stay sixteenths, even with fewer of them in a beat.
  ({List<Note> notes, bool isCustom})? _sameSubdivision(
    Section section,
    int top,
    int bottom,
  ) {
    final wasCompound = _engine.isCompound(section.timeTop, section.timeBottom);
    if (section.isCustom || wasCompound != _engine.isCompound(top, bottom)) {
      return null;
    }
    final kinds = section.notes.toSet();
    for (final subdivision in _engine.subdivisionsIn(top, bottom)) {
      final isSame = kinds.length == 1
          ? setEquals(subdivision.notes.toSet(), kinds)
          : listEquals(subdivision.notes, section.notes);
      if (isSame) return (notes: subdivision.notes, isCustom: false);
    }
    return null;
  }

  /// The note that lasts one beat, which the first built-in subdivision is.
  Note _beatNote(int top, int bottom) =>
      _engine.subdivisionsIn(top, bottom).first.notes.single;

  /// Plays these notes on every beat, also when a polyrhythm took their place before.
  void useSubdivision(List<Note> notes) => _useNotes(notes, isCustom: false);

  /// Does nothing unless [canUse] says it can.
  void usePattern(SavedPattern pattern) {
    if (canUse(pattern)) _useNotes(pattern.notes, isCustom: true);
  }

  /// Whether the pattern is written for the beat of this time signature. A pattern made in 6/8
  /// may have eighth duplets, which 4/4 does not.
  bool canUse(SavedPattern pattern) =>
      _engine.canPlay(_withNotes(pattern.notes, isCustom: true));

  void _useNotes(List<Note> notes, {required bool isCustom}) =>
      _change(_withNotes(notes, isCustom: isCustom));

  Section _withNotes(List<Note> notes, {required bool isCustom}) =>
      _section.copyWith(notes: notes, isCustom: isCustom).withPolyrhythm(null);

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
