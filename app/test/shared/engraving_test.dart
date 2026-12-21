import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart';
import 'package:sh4downome/shared/notation/engraving.dart';

void main() {
  test('sixteenths are written as in the designs', () {
    final engraving = Engraving(equalNotes(4, NoteValue.sixteenth));
    expect(engraving.width, 70);
    expect([for (var i = 0; i < 4; i++) engraving.headX(i)], [9, 25, 41, 57]);
    expect(engraving.beams.map((beam) => beam.top), [13, 18]);
    for (final beam in engraving.beams) {
      expect(beam.left, closeTo(12.2, .01));
      expect(beam.right, closeTo(61.9, .01));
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

  test('six 16th triplets are written as one group of six', () {
    final six = Engraving(equalNotes(6, NoteValue.sixteenth, tuplet: 3));
    expect(six.numbers.single.number, 6);
  });

  test('a tuplet has one number in its middle, also over rests', () {
    final beamed = Engraving(equalNotes(3, NoteValue.eighth, tuplet: 3));
    expect(beamed.numbers.single.number, 3);
    expect(beamed.numbers.single.middle, closeTo(29.05, .01));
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
