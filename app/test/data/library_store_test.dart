import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/app_folder.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/library_store.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/data/piece_file.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';
import '../support/real_engine.dart';

const _pattern = [
  Note(value: NoteValue.eighth, isDotted: true, stroke: Stroke.accent),
  Note(
    value: NoteValue.eighth,
    isDotted: false,
    tuplet: 3,
    stroke: Stroke.rest,
  ),
];

final _library = Library(
  pieces: [
    designPiece.select(3),
    Piece(
      name: 'Été "ü" 🎵',
      sections: [
        const Section(
          label: '',
          bpm: 300,
          timeTop: 7,
          timeBottom: 8,
          accents: [true, false],
          notes: _pattern,
          isCustom: true,
        ),
        sectionWith().withPolyrhythm(
          const Polyrhythm(main: 5, secondary: 4, isPerBeat: false),
        ),
      ],
      selected: 1,
    ),
  ],
  openIndex: 1,
  patterns: const [SavedPattern(name: 'Mine', notes: _pattern)],
);

void main() {
  late final Engine engine;
  late Directory directory;
  late LibraryFolder folder;
  setUpAll(() async => engine = await loadRealEngine());
  setUp(() {
    directory = Directory.systemTemp.createTempSync('sh4downome');
    folder = LibraryFolder(AppFolder(directory));
  });
  tearDown(() => directory.deleteSync(recursive: true));

  File file(String name) => File('${directory.path}/$name');
  List<String> files() => [
    for (final entry in directory.listSync()) entry.uri.pathSegments.last,
  ];

  test('everything comes back as it was saved', () async {
    await folder.save(Library.empty);
    await folder.save(_library);
    expect(files(), ['pieces.json']);

    final loaded = await folder.load(engine);
    expect(loaded.problem, isNull);
    expect(writePieceFile(loaded.library), writePieceFile(_library));
    final piece = loaded.library.piece;
    expect(piece.name, 'Été "ü" 🎵');
    expect(piece.selected, 1);
    expect(piece.sections.first.notes, _pattern);
    expect(piece.section.polyrhythm?.main, 5);
    expect(loaded.library.pieces.first.section.label, 'Section 4');
    expect(loaded.library.patterns.single.notes, _pattern);
  });

  test('the folder is made when it is not there', () async {
    folder = LibraryFolder(AppFolder(Directory('${directory.path}/a/b')));
    expect((await folder.load(engine)).library, Library.empty);
    await folder.save(_library);
    expect((await folder.load(engine)).library.pieces, hasLength(2));
  });

  test('the first time, the pieces of the Qt app are read', () async {
    final text = jsonEncode({
      'presets': {
        'From Qt': {
          'sections': [
            {'label': 'A', 'tempo': 77, 'numerator': 3, 'denominator': 4},
          ],
        },
      },
    });
    file('presets.json').writeAsStringSync(text);
    final loaded = await folder.load(engine);
    expect(loaded.library.piece.name, 'From Qt');
    expect(loaded.library.piece.section.bpm, 77);

    await folder.save(_library);
    expect(file('presets.json').readAsStringSync(), text);
    expect((await folder.load(engine)).library.piece.name, isNot('From Qt'));
  });

  test('a damaged file is kept', () async {
    for (final damaged in ['', '{"version": 1, "pie', '{"version": 2}']) {
      file('pieces.json').writeAsStringSync(damaged);
      final loaded = await folder.load(engine);
      expect(loaded.library, Library.empty);
      expect(loaded.problem, startsWith('Your pieces could not be read. '));
      final kept = files().singleWhere((name) => name.contains('before'));
      expect(loaded.problem, endsWith(kept));
      expect(file(kept).readAsStringSync(), damaged);
      file(kept).deleteSync();
    }
  });

  test('what is left of a damaged file is used', () async {
    final json = jsonDecode(writePieceFile(_library)) as Map<String, Object?>;
    final pieces = json['pieces']! as List<Object?>;
    final sections = (pieces.first! as Map<String, Object?>)['sections']!;
    ((sections as List<Object?>)[1]! as Map<String, Object?>)['time'] = [4, 3];
    pieces.add('nothing');
    json['patterns'] = [
      {
        'name': 'Impossible',
        'notes': [
          {'value': 'whole', 'tuplet': 3},
        ],
      },
    ];
    file('pieces.json').writeAsStringSync(jsonEncode(json));

    final loaded = await folder.load(engine);
    expect(loaded.library.pieces, hasLength(2));
    expect(loaded.library.pieces.first.sections, hasLength(7));
    expect(loaded.library.patterns, isEmpty);
    expect(
      loaded.problem,
      startsWith('Could not be read: 16th 4/4, section 2, and 2 more. '),
    );
    expect(files(), hasLength(2));
  });
}
