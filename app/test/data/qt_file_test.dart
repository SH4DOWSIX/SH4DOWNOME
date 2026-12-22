import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/qt_file.dart';
import 'package:sh4downome/data/qt_notes.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/real_engine.dart';

void main() {
  late final Engine engine;
  setUpAll(() async => engine = await loadRealEngine());

  ReadPieces read(Object? json) => readQtFile(jsonEncode(json), engine);

  Map<String, Object?> pulse(
    String name, {
    bool isRest = false,
    bool accent = false,
  }) => {'noteValue': name, 'isRest': isRest, 'accent': accent};
  Map<String, Object?> share(num duration, {bool isDotted = false}) => {
    'duration': duration,
    'isDotted': isDotted,
    'isRest': false,
    'accent': false,
  };
  Map<String, Object?> section(
    List<Map<String, Object?>> pulses, {
    int top = 4,
    int bottom = 4,
    int category = 0,
    String patternName = 'Quarter Note',
    Map<String, Object?> changes = const {},
  }) => {
    'label': 'Verse',
    'tempo': 90,
    'numerator': top,
    'denominator': bottom,
    'accents': [true, for (var beat = 1; beat < top; beat++) false],
    'subdivisionPattern': {
      'category': category,
      'name': patternName,
      'pulses': pulses,
    },
    'hasPolyrhythm': false,
    ...changes,
  };
  Section readSection(Map<String, Object?> json) => read({
    'presets': {
      'Piece': {
        'sections': [json],
      },
    },
    'customPatterns': <Object?>[],
  }).pieces.single.section;

  /// Such as `quarter.` with a dot, or `eighth3` in a triplet.
  List<String> written(List<Note> notes) => [
    for (final note in notes)
      '${note.value.name}${note.isDotted ? '.' : ''}${note.tuplet ?? ''}',
  ];

  test('a section keeps everything', () {
    final read = readSection(
      section(
        [pulse('Eighth'), pulse('Eighth', isRest: true)],
        top: 3,
        changes: {
          'hasPolyrhythm': true,
          'polyrhythm': {
            'primaryBeats': 4,
            'secondaryBeats': 3,
            'perBeat': true,
          },
        },
      ),
    );
    expect(read.label, 'Verse');
    expect(read.bpm, 90);
    expect((read.timeTop, read.timeBottom), (3, 4));
    expect(read.accents, [true, false, false]);
    expect(written(read.notes), ['eighth', 'eighth']);
    expect(read.notes.last.stroke, Stroke.rest);
    expect(read.isCustom, isFalse);
    expect(
      read.polyrhythm,
      const Polyrhythm(main: 4, secondary: 3, isPerBeat: true),
    );
  });

  test('a custom pattern keeps its accents, and can be chosen again', () {
    final found = read({
      'presets': {
        'Piece': {
          'sections': [
            section(
              [pulse('DottedEighth', accent: true), pulse('TripletEighth')],
              category: 3,
              patternName: 'Mine',
            ),
          ],
        },
      },
      'customPatterns': [
        {
          'category': 3,
          'name': 'Other',
          'pulses': [pulse('Half')],
        },
        {'category': 3, 'name': 'Empty', 'pulses': <Object?>[]},
      ],
    });
    final section_ = found.pieces.single.section;
    expect(section_.isCustom, isTrue);
    expect(written(section_.notes), ['eighth.', 'eighth3']);
    expect(section_.notes.first.stroke, Stroke.accent);
    expect(found.patterns.map((pattern) => pattern.name), ['Other', 'Mine']);
  });

  group('in compound time', () {
    // A beat of 6/8 is a dotted quarter: three eighths, or six 16ths.
    test('notes that fill the beat stay as they are', () {
      for (final notes in [
        ['DottedQuarter'],
        ['Eighth', 'Eighth', 'Eighth'],
        ['Quarter', 'Eighth'],
        ['DupletNote', 'DupletNote'],
      ]) {
        final read = readSection(
          section(notes.map(pulse).toList(), top: 6, bottom: 8),
        );
        expect(read.isCustom, isFalse, reason: '$notes');
        expect(engine.barOf(read).length, 2);
      }
      final read = readSection(
        section(
          [for (var i = 0; i < 6; i++) pulse('Sixteenth')],
          top: 12,
          bottom: 8,
        ),
      );
      expect(written(read.notes), List.filled(6, 'sixteenth'));
    });

    test('duplets and quadruplets are written as eighths', () {
      for (final (name, number) in [('DupletNote', 2), ('QuartupletNote', 4)]) {
        final notes = List.filled(number, pulse(name));
        final read = readSection(section(notes, top: 6, bottom: 8));
        expect(written(read.notes), List.filled(number, 'eighth$number'));
      }
    });

    test('notes that version 3 made a third too short are repaired', () {
      for (final (saved, expected) in [
        // "Dotted Quarter" and "Quarter Note"
        (['Quarter'], ['quarter.']),
        // "Eighths (3 per beat)"
        (List.filled(3, 'TripletEighth'), List.filled(3, 'eighth')),
        // "Sixteenths (6 per beat)"
        (List.filled(6, 'TripletSixteenth'), List.filled(6, 'sixteenth')),
        // Saved by version 2 as two thirds and one third of a beat
        (['TripletQuarter', 'TripletEighth'], ['quarter', 'eighth']),
      ]) {
        final read = readSection(
          section(saved.map(pulse).toList(), top: 6, bottom: 8),
        );
        expect(written(read.notes), expected);
        expect(read.isCustom, isFalse);
        expect(engine.barOf(read).length, 2, reason: 'two beats');
      }
    });

    test('a repaired rhythm that never filled a beat repeats by itself', () {
      final read = readSection(
        section(
          [pulse('Eighth'), pulse('TripletSixteenth')],
          top: 6,
          bottom: 8,
          patternName: 'Dotted Eighth + Sixteenth',
        ),
      );
      expect(written(read.notes), ['eighth.', 'sixteenth']);
      expect(read.isCustom, isTrue);
    });

    test('custom patterns are not repaired', () {
      final read = readSection(
        section([pulse('Quarter')], top: 6, bottom: 8, category: 3),
      );
      expect(written(read.notes), ['quarter']);
    });
  });

  test('a beat of simple time was a quarter, and is now the bottom note', () {
    // In 3/8 the Qt app played its quarter once each beat: an eighth.
    final read = readSection(section([pulse('Quarter')], top: 3, bottom: 8));
    expect(written(read.notes), ['eighth']);
    expect(read.isCustom, isFalse);
    expect(engine.barOf(read).length, 3);
    expect(read.bpm, 90);
  });

  test('time signatures that are now compound keep how they sound', () {
    // 6/4 counted six quarters, and now counts two dotted halves.
    final read = readSection(section([pulse('Quarter')], top: 6));
    expect(written(read.notes), List.filled(3, 'quarter'));
    expect(read.bpm, 30);
    expect(read.accents, [true, false]);
    expect(engine.barOf(read).length, 2, reason: "two beats");
  });

  test('files of version 2 have shares of a beat instead of notes', () {
    List<String> notes(
      List<Map<String, Object?>> pulses, {
      bool isCompound = false,
    }) {
      final json = isCompound
          ? section(pulses, top: 6, bottom: 8)
          : section(pulses);
      final found = read({
        'Old piece': {
          'sections': [json],
        },
      });
      expect(found.pieces.single.name, 'Old piece');
      return written(found.pieces.single.section.notes);
    }

    expect(notes([share(1)]), ['quarter']);
    expect(notes([share(.75, isDotted: true), share(.25)]), [
      'eighth.',
      'sixteenth',
    ]);
    expect(notes(List.filled(3, share(1 / 3))), List.filled(3, 'eighth3'));
    expect(notes(List.filled(6, share(1 / 6))), List.filled(6, 'sixteenth3'));
    expect(notes(List.filled(5, share(.2))), List.filled(5, 'sixteenth5'));
    expect(notes(List.filled(7, share(1 / 7))), List.filled(7, 'sixteenth7'));

    expect(notes([share(1, isDotted: true)], isCompound: true), ['quarter.']);
    expect(
      notes(List.filled(3, share(1 / 3)), isCompound: true),
      List.filled(3, 'eighth'),
    );
    expect(
      notes(List.filled(6, share(1 / 6)), isCompound: true),
      List.filled(6, 'sixteenth'),
    );
    expect(
      notes(List.filled(5, share(.2)), isCompound: true),
      List.filled(5, 'sixteenth5'),
    );
  });

  test('files of version 1 have one click for every beat', () {
    for (final (top, bottom, expected) in [
      (4, 4, ['quarter']),
      (6, 8, ['quarter.']),
      // Six quarter beats, now two dotted halves
      (6, 4, ['quarter', 'quarter', 'quarter']),
    ]) {
      final json = section([], top: top, bottom: bottom)
        ..remove('subdivisionPattern');
      expect(written(readSection(json).notes), expected);
    }
  });

  test('a ratio without a span is for the whole bar, as it was then', () {
    final read = readSection(
      section(
        [pulse('Quarter')],
        changes: {
          'hasPolyrhythm': true,
          'polyrhythm': {'primaryBeats': 2, 'secondaryBeats': 3},
        },
      ),
    );
    expect(read.polyrhythm?.isPerBeat, isFalse);
  });

  test('what cannot be read is named, and the rest is kept', () {
    final good = section([pulse('Quarter')]);
    final found = read({
      'presets': {
        'Damaged': {
          'sections': [
            good,
            {'label': 'No tempo'},
            section([pulse('Quarter')], bottom: 3),
            section([pulse('Quarter')], top: 260),
            'nothing',
          ],
        },
        'Empty': {'sections': <Object?>[]},
        '  ': {
          'sections': [good],
        },
      },
    });
    expect(found.pieces.map((piece) => piece.name), ['Damaged', 'Empty']);
    expect(found.pieces.first.sections, hasLength(1));
    expect(found.pieces.last.sections, hasLength(1));
    expect(found.unreadable, [
      for (final number in [2, 3, 4, 5]) 'Damaged, section $number',
    ]);
  });

  test('every note name of the Qt app is known', () {
    const values = {
      'Quarter': [2, 3, 4, 5, 6, 7],
      'Eighth': [2, 3, 4, 5, 6, 7, 8, 9],
      'Sixteenth': [2, 3, 4, 5, 6, 7, 8, 9],
      'ThirtySecond': [3],
    };
    const tuplets = {
      2: 'Duplet',
      3: 'Triplet',
      4: 'Quadruplet',
      5: 'Quintuplet',
      6: 'Sextuplet',
      7: 'Septuplet',
      8: 'Octuplet',
      9: 'Nonuplet',
    };
    for (final MapEntry(key: value, value: numbers) in values.entries) {
      for (final number in numbers) {
        final read = readQtNotes({
          'pulses': [pulse('${tuplets[number]}$value')],
        }, isCompound: false);
        final name = value[0].toLowerCase() + value.substring(1);
        expect(written(read), ['$name$number']);
      }
    }
  });

  test('another kind of file is refused', () {
    for (final text in ['', 'text', '[]', '{"presets": 3}']) {
      expect(() => readQtFile(text, engine), throwsFormatException);
    }
  });
}
