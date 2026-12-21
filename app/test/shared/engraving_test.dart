import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart';
import 'package:sh4downome/shared/notation/engraving.dart';

void main() {
  test('sixteenths are written as in the designs', () {
    final engraving = Engraving(equalNotes(4, NoteValue.sixteenth));
    expect(engraving.width, 70);
    expect([for (var i = 0; i < 4; i++) engraving.headX(i)], [9, 25, 41, 57]);
    expect(engraving.beams.map((beam) => beam.top), [13, 17.5]);
    for (final beam in engraving.beams) {
      expect(beam.left, closeTo(engraving.stemX(0), .01));
      expect(
        beam.right,
        closeTo(engraving.stemX(3) + Engraving.stemWidth, .01),
      );
      expect(beam.height, closeTo(.48 * Engraving.space, .01));
    }
    expect(engraving.numbers, isEmpty);
  });

  test('a 16th after a dotted eighth has a short beam towards it', () {
    final engraving = Engraving([
      written(NoteValue.eighth, isDotted: true),
      written(NoteValue.sixteenth),
    ]);
    final [first, second] = engraving.beams;
    expect(first.width, greaterThan(20));
    expect(second.width, closeTo(8, .01));
    expect(second.right, first.right);
  });

  test('a rest breaks a beam, and a note on its own keeps its flag', () {
    final engraving = Engraving([
      written(NoteValue.eighth),
      written(NoteValue.eighth, stroke: Stroke.rest),
      written(NoteValue.sixteenth),
      written(NoteValue.sixteenth),
    ]);
    expect(
      [for (var i = 0; i < 4; i++) engraving.isBeamed(i)],
      [false, false, true, true],
    );
    expect(engraving.beams, hasLength(2));
  });

  test('notes have LilyPond proportions', () {
    const space = Engraving.space;
    expect(Engraving.headY - Engraving.stemTop, 3.5 * space);
    expect(Engraving.stemWidth, closeTo(.13 * space, .01));

    // Every head is drawn at the same scale: a filled head is about 1.3 spaces wide.
    expect(headWidth(NoteValue.quarter) / space, closeTo(1.30, .01));
    expect(headWidth(NoteValue.half) / space, closeTo(1.38, .01));
    expect(headWidth(NoteValue.whole) / space, closeTo(1.96, .01));

    final notes = [
      written(NoteValue.half),
      written(NoteValue.eighth, stroke: Stroke.rest),
      written(NoteValue.thirtySecond),
      written(NoteValue.sixtyFourth, stroke: Stroke.rest),
      written(NoteValue.sixtyFourth),
    ];
    final engraving = Engraving(notes);
    for (final (index, note) in notes.indexed) {
      if (note.stroke == Stroke.rest) continue;
      final rightOfHead = engraving.headX(index) + headWidth(note.value) / 2;
      final rightOfStem = engraving.stemX(index) + Engraving.stemWidth;
      expect(rightOfStem, closeTo(rightOfHead, .001), reason: '$index');
    }
    final stems = [for (var i = 0; i < 5; i++) engraving.stemTopOf(i)];
    expect(stems[0], Engraving.stemTop);
    expect(Engraving.headY - stems[2], 4.25 * space);
    expect(Engraving.headY - stems[4], 5 * space);
  });

  test('six 16th triplets are written as one group of six', () {
    final six = Engraving(equalNotes(6, NoteValue.sixteenth, tuplet: 3));
    expect(six.numbers.single.number, 6);
  });

  test('a tuplet has one number in its middle, also over rests', () {
    final beamed = Engraving(equalNotes(3, NoteValue.eighth, tuplet: 3));
    expect(beamed.numbers.single.number, 3);
    expect(
      beamed.numbers.single.middle,
      closeTo(beamed.stemX(1) + Engraving.stemWidth / 2, .01),
    );
    expect(beamed.numbers.single.needsBracket, isFalse);

    final withRest = Engraving([
      written(NoteValue.eighth, tuplet: 3, stroke: Stroke.rest),
      ...equalNotes(2, NoteValue.eighth, tuplet: 3),
    ]);
    expect(withRest.numbers.single.needsBracket, isTrue);
    final quarters = Engraving(equalNotes(2, NoteValue.quarter, tuplet: 2));
    expect(quarters.numbers.single.needsBracket, isTrue);
  });
}
