import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/names.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/fake_engine.dart';

void main() {
  Library libraryWith(List<String> names, {int open = 0}) => Library(
    pieces: [
      for (final name in names) Piece(name: name, sections: [sectionWith()]),
    ],
    openIndex: open,
  );
  List<String> found(Library library, String text) => [
    for (final index in library.search(text)) library.pieces[index].name,
  ];

  test('pieces are found by any part of their name, in alphabetical order', () {
    final library = libraryWith(['ancora 6/8', 'Étude', 'Zebra', 'Ancora 4/4']);
    expect(found(library, ''), ['Ancora 4/4', 'ancora 6/8', 'Zebra', 'Étude']);
    expect(found(library, ' CORA '), ['Ancora 4/4', 'ancora 6/8']);
    expect(found(library, 'waltz'), isEmpty);
  });

  test('a new piece is opened, and keeps the others', () {
    final library = libraryWith(['A', 'B'])
        .addPiece(Piece(name: 'C', sections: [sectionWith()]));
    expect(library.piece.name, 'C');
    expect(library.names, {'A', 'B', 'C'});
  });

  test('a renamed piece keeps its sections and stays open', () {
    final before = libraryWith(['A', 'B'], open: 1);
    final library = before.renamePiece(1, 'C');
    expect(library.piece.name, 'C');
    expect(library.piece.sections, before.piece.sections);
    expect(library.names, {'A', 'C'});
  });

  test('deleting another piece keeps the open one open', () {
    final library = libraryWith(['A', 'B', 'C'], open: 1);
    expect(library.removePiece(0).piece.name, 'B');
    expect(library.removePiece(2).piece.name, 'B');
  });

  test('deleting the open piece opens the first in the alphabet', () {
    final library = libraryWith(['C', 'B', 'A'], open: 1).removePiece(1);
    expect(library.piece.name, 'A');
    expect(library.names, {'A', 'C'});
  });

  test('after the last piece comes a new one', () {
    final library = libraryWith(['A']).removePiece(0);
    expect(library.pieces, hasLength(1));
    expect(library.piece.name, Library.empty.piece.name);
  });

  test('a free name counts on from the one that is taken', () {
    expect(freeName('Andantino', {'Andantino'}), 'Andantino 2');
    expect(freeName('A', {'A', 'A 2', 'A 3'}), 'A 4');
    expect(freeName('A 2', {'A', 'A 2'}), 'A 3');
    expect(freeName('4', {'4'}), '4 2');
    const long = 'A 99999999999999999999';
    expect(freeName(long, {long}), '$long 2');
  });

  test('imported pieces take the place of those with their name', () {
    final imported = [
      Piece(
        name: 'B',
        sections: [sectionWith(label: 'New B')],
      ),
      Piece(
        name: 'D',
        sections: [sectionWith(label: 'New D')],
      ),
    ];
    final library = libraryWith([
      'A',
      'B',
      'C',
    ], open: 2).importPieces(imported, const []);
    expect(
      [for (final piece in library.pieces) piece.name],
      ['A', 'B', 'C', 'D'],
    );
    expect(library.pieces[1].section.label, 'New B');
    expect(library.piece.name, 'C');
  });

  test('imported patterns are added if their name is free', () {
    const quarter = Note(
      value: NoteValue.quarter,
      isDotted: false,
      stroke: Stroke.normal,
    );
    const rest = Note(
      value: NoteValue.quarter,
      isDotted: false,
      stroke: Stroke.rest,
    );
    final library =
        Library(
          pieces: libraryWith(['A']).pieces,
          patterns: const [
            SavedPattern(name: 'Mine', notes: [quarter]),
          ],
        ).importPieces(const [], const [
          SavedPattern(name: 'Mine', notes: [rest]),
          SavedPattern(name: 'Theirs', notes: [rest]),
          SavedPattern(name: 'Theirs', notes: [quarter]),
        ]);
    expect(library.patternNames, {'Mine', 'Theirs'});
    expect(library.patterns.first.notes, [quarter]);
    expect(library.patterns.last.notes, [rest]);
  });

  group('Saving a pattern', () {
    const eighth = Note(
      value: NoteValue.eighth,
      isDotted: false,
      stroke: Stroke.normal,
    );
    const quarter = Note(
      value: NoteValue.quarter,
      isDotted: false,
      stroke: Stroke.normal,
    );
    final old = SavedPattern(name: 'Old', notes: const [eighth, eighth]);
    Section custom(List<Note> notes, String label) =>
        sectionWith(label: label, notes: notes).copyWith(isCustom: true);

    test('a new pattern is added at the end', () {
      final library = Library(
        pieces: libraryWith(['A']).pieces,
        patterns: [old],
      ).savePattern(SavedPattern(name: 'New', notes: const [quarter]));
      expect(library.patternNames, {'Old', 'New'});
      expect(library.patterns.last.notes, [quarter]);
    });

    test('a changed pattern is changed for the sections of the open piece', () {
      Piece piece(String name) => Piece(
        name: name,
        sections: [
          custom(old.notes, 'Uses it'),
          sectionWith(label: 'Same notes, not custom', notes: old.notes),
          custom(const [quarter], 'Another pattern'),
        ],
      );
      final library =
          Library(
            pieces: [piece('Open'), piece('Closed')],
            patterns: [old],
          ).savePattern(
            SavedPattern(name: 'Renamed', notes: const [quarter]),
            index: 0,
          );

      expect(library.patterns.single.name, 'Renamed');
      expect(
        [for (final section in library.piece.sections) section.notes],
        [
          [quarter],
          old.notes,
          [quarter],
        ],
      );
      expect(library.pieces[1].sections.first.notes, old.notes);
    });
  });
}
