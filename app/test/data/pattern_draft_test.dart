import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/pattern_draft.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/real_engine.dart';

void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  Note note(
    NoteValue value, {
    bool isDotted = false,
    int? tuplet,
    Stroke stroke = Stroke.normal,
  }) => Note(value: value, isDotted: isDotted, tuplet: tuplet, stroke: stroke);

  final eighth = note(NoteValue.eighth);
  final quarter = note(NoteValue.quarter);
  final sixteenth = note(NoteValue.sixteenth);
  const empty = PatternDraft(name: 'Mine');

  group('Writing', () {
    test('Add adds the next note at the end', () {
      final draft = empty.add().change(quarter).add();
      expect(draft.notes, [eighth, quarter]);
      expect(draft.selected, isNull);
    });

    test('a selected note is changed in place', () {
      final draft = empty.add().add().select(0).change(quarter);
      expect(draft.notes, [quarter, eighth]);
      expect(draft.selected, 0);
      expect(draft.next, eighth, reason: 'Add still adds the same');
    });

    test('pressing the selected note again lets it go', () {
      final draft = empty.add().select(0);
      expect(draft.chosen, eighth);
      expect(draft.select(0).selected, isNull);
      expect(draft.select(0).chosen, PatternDraft.firstNext);
    });

    test('Insert after copies the selected note, and selects the copy', () {
      final draft = empty.add().change(quarter).add().select(0).insertAfter();
      expect(draft.notes, [eighth, eighth, quarter]);
      expect(draft.selected, 1);
    });

    test('a common rhythm goes after the selected note, or at the end', () {
      final atEnd = empty.add().addAll([sixteenth, sixteenth]);
      expect(atEnd.notes, [eighth, sixteenth, sixteenth]);
      expect(atEnd.selected, isNull);

      final inside = empty.add().add().select(0).addAll([quarter, quarter]);
      expect(inside.notes, [eighth, quarter, quarter, eighth]);
      expect(inside.selected, 2, reason: 'the last one added');
    });

    test('Remove takes the selected note away', () {
      final draft = empty.add().change(quarter).add().select(1).remove();
      expect(draft.notes, [eighth]);
      expect(draft.selected, isNull);
    });

    test('Clear empties the pattern, unless it is empty already', () {
      expect(empty.add().add().clear().notes, isEmpty);
      expect(empty.clear(), same(empty));
    });
  });

  group('Undo', () {
    test('goes back one change at a time', () {
      final draft = empty.add().add().select(1).change(quarter);
      expect(draft.undo().notes, [eighth, eighth]);
      expect(draft.undo().undo().notes, [eighth]);
      expect(draft.undo().undo().undo().notes, isEmpty);
      expect(draft.undo().undo().undo().canUndo, isFalse);
    });

    test('lets go of the selected note', () {
      expect(empty.add().add().select(1).remove().undo().selected, isNull);
    });

    test('choosing the next note or a note to change is not undone', () {
      final draft = empty.add().change(quarter).select(0).deselect();
      expect(draft.history, hasLength(1));
    });

    test('remembers the last ${PatternDraft.mostUndos} changes', () {
      var draft = empty;
      for (var count = 0; count < PatternDraft.mostUndos + 10; count++) {
        draft = draft.add();
      }
      expect(draft.history, hasLength(PatternDraft.mostUndos));
      for (var count = 0; count < PatternDraft.mostUndos; count++) {
        draft = draft.undo();
      }
      expect(draft.notes, hasLength(10));
    });
  });

  group('Choices', () {
    /// In 4/4.
    bool canWrite(Note note) => music.canWrite(note, 4, 4);

    test('a dot or tuplet that the new value cannot have goes', () {
      final dotted = note(NoteValue.eighth, isDotted: true);
      expect(dotted.withValue(NoteValue.quarter, canWrite).isDotted, isTrue);
      expect(
        dotted.withValue(NoteValue.sixtyFourth, canWrite).isDotted,
        isFalse,
      );

      // Five in a beat are 16ths in 4/4.
      final quintuplet = note(NoteValue.sixteenth, tuplet: 5);
      expect(quintuplet.withValue(NoteValue.eighth, canWrite).tuplet, isNull);
      final triplet = note(NoteValue.eighth, tuplet: 3);
      expect(triplet.withValue(NoteValue.thirtySecond, canWrite).tuplet, 3);
    });

    test('an accent stays when the value changes', () {
      final accented = note(NoteValue.eighth, stroke: Stroke.accent);
      expect(
        accented.withValue(NoteValue.half, canWrite).stroke,
        Stroke.accent,
      );
    });

    test('a dot and a tuplet take each other away', () {
      final dotted = quarter.switchDot();
      expect(dotted.isDotted, isTrue);
      final triplet = dotted.withTuplet(3);
      expect((triplet.isDotted, triplet.tuplet), (false, 3));
      final dottedAgain = triplet.switchDot();
      expect((dottedAgain.isDotted, dottedAgain.tuplet), (true, null));
    });

    test('a rest has no accent', () {
      final accented = quarter.switchAccent();
      expect(accented.stroke, Stroke.accent);
      final rest = accented.switchRest();
      expect(rest.stroke, Stroke.rest);
      expect(rest.canBeAccented, isFalse);
      expect(rest.switchRest().stroke, Stroke.normal);
    });

    test('only what is written in the time signature is offered', () {
      expect(quarter.canBeDotted(canWrite), isTrue);
      expect(note(NoteValue.whole).canBeDotted(canWrite), isTrue);
      expect(note(NoteValue.sixtyFourth).canBeDotted(canWrite), isFalse);
      expect(note(NoteValue.half).canBeInTuplet(3, canWrite), isTrue);
      expect(note(NoteValue.whole).canBeInTuplet(3, canWrite), isFalse);
      // A tuplet other than a triplet fills one beat, in the note that does so.
      expect(note(NoteValue.sixteenth).canBeInTuplet(7, canWrite), isTrue);
      expect(quarter.canBeInTuplet(7, canWrite), isFalse);
      expect(note(NoteValue.eighth).canBeInTuplet(2, canWrite), isFalse);
      bool inSixEight(Note note) => music.canWrite(note, 6, 8);
      expect(note(NoteValue.eighth).canBeInTuplet(2, inSixEight), isTrue);
      bool inTwoTwo(Note note) => music.canWrite(note, 2, 2);
      expect(note(NoteValue.eighth).canBeInTuplet(5, inTwoTwo), isTrue);
      expect(note(NoteValue.sixteenth).canBeInTuplet(5, inTwoTwo), isFalse);
    });
  });
}
