import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';

void main() {
  Piece pieceWith(int sections, {int selected = 0}) => Piece(
    name: 'Piece',
    sections: [
      for (var number = 1; number <= sections; number++)
        sectionWith(label: '$number', bpm: 100 + number),
    ],
    selected: selected,
  );
  List<String> labels(Piece piece) => [
    for (final section in piece.sections) section.label,
  ];

  test('a new section is a copy below the chosen one, and is chosen', () {
    final piece = pieceWith(3, selected: 1).addSection();
    expect(labels(piece), ['1', '2', 'Section 4', '3']);
    expect(piece.selected, 2);
    expect(piece.section.bpm, 102);
  });

  test('after a section is removed, the one in its place is chosen', () {
    final first = pieceWith(3).removeSection();
    expect(labels(first), ['2', '3']);
    expect(first.section.label, '2');
    final last = pieceWith(3, selected: 2).removeSection();
    expect(labels(last), ['1', '2']);
    expect(last.section.label, '2');
  });

  test('the last section stays', () {
    expect(labels(pieceWith(1).removeSection()), ['1']);
  });

  test('a section moves as far as there are places', () {
    final down = pieceWith(3).moveSection(1);
    expect(labels(down), ['2', '1', '3']);
    expect(down.selected, 1);
    expect(labels(down.moveSection(5)), ['2', '3', '1']);
    expect(labels(down.moveSection(-5)), ['1', '2', '3']);
  });

  test('an edit keeps the rest of the section', () {
    const ratio = Polyrhythm(main: 3, secondary: 2, isPerBeat: true);
    final section = sectionWith(
      beats: 3,
      notes: sixteenths,
    ).withPolyrhythm(ratio).copyWith(bpm: 77);
    expect(section.bpm, 77);
    expect(section.polyrhythm, ratio);
    expect(section.timeTop, 3);
    expect(section.notes, sixteenths);
    expect(section.withPolyrhythm(null).polyrhythm, isNull);
  });
}
