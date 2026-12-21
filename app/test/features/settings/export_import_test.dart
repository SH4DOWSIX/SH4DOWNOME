import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/library_editor.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/data/piece_file.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/engine/engine.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

const _swing = SavedPattern(
  name: 'Swing',
  notes: [
    Note(
      value: NoteValue.quarter,
      isDotted: false,
      tuplet: 3,
      stroke: Stroke.accent,
    ),
    Note(
      value: NoteValue.eighth,
      isDotted: false,
      tuplet: 3,
      stroke: Stroke.normal,
    ),
  ],
);

void main() {
  Future<void> press(WidgetTester tester, Pattern label) async {
    final found = find.bySemanticsLabel(label);
    await tester.ensureVisible(found);
    await tester.tap(found);
    // While playing, frames go on and on.
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump();
    }
  }

  Future<void> pressText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump();
    }
  }

  Future<(FakeEngine, FakePieceFiles)> open(
    WidgetTester tester, {
    String? toOpen,
    Settings settings = const Settings(),
  }) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    final files = FakePieceFiles()..toOpen = toOpen;
    await openApp(
      tester,
      engine,
      library: Library(pieces: designLibrary.pieces, patterns: const [_swing]),
      settings: settings,
      pieceFiles: files,
    );
    await press(tester, 'Settings');
    engine.commands.clear();
    return (engine, files);
  }

  Library libraryOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MainWindow)))
          .read(libraryProvider);

  Piece pieceNamed(WidgetTester tester, String name) =>
      libraryOf(tester).pieces.singleWhere((piece) => piece.name == name);

  /// A file with these pieces, each with one section of this label.
  String fileWith(List<String> names, {String label = 'Theirs'}) =>
      writeExportFile(
        [
          for (final name in names)
            Piece(
              name: name,
              sections: [sectionWith(label: label)],
            ),
        ],
        const [_swing],
      );

  testWidgets('the rows say what the user calls them', (tester) async {
    await open(tester, settings: const Settings(wording: Wording.songs));
    expect(find.bySemanticsLabel('Export songs'), findsOneWidget);
    expect(find.bySemanticsLabel('Import songs'), findsOneWidget);
  });

  group('Export', () {
    testWidgets('the chosen pieces are saved with every pattern', (
      tester,
    ) async {
      final (_, files) = await open(tester);
      await press(tester, 'Export pieces');
      expect(find.text('9 selected'), findsOneWidget);
      expect(find.text('Export 9 pieces'), findsOneWidget);

      await press(tester, 'Select none');
      expect(find.text('0 selected'), findsOneWidget);
      await press(tester, 'Export 0 pieces');
      expect(files.saved, isEmpty);

      await press(tester, '4th 4/4');
      await press(tester, 'Andantino');
      await press(tester, 'Export 2 pieces');
      final MapEntry(key: name, value: text) = files.saved.entries.single;
      expect(name, matches(RegExp(r'^SH4DOWNOME pieces \d{4}-\d\d-\d\d$')));
      final json = jsonDecode(text) as Map<String, Object?>;
      expect(
        [
          for (final piece in json['pieces']! as List<Object?>)
            (piece! as Map<String, Object?>)['name'],
        ],
        ['4th 4/4', 'Andantino'],
      );
      expect(json['patterns'], hasLength(1));
      expect(json.containsKey('open'), isFalse);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('All chooses every piece again', (tester) async {
      await open(tester);
      await press(tester, 'Export pieces');
      await press(tester, 'Andantino');
      expect(find.text('Export 8 pieces'), findsOneWidget);
      await press(tester, 'Select all');
      expect(find.text('Export 9 pieces'), findsOneWidget);
    });

    testWidgets('with one piece, the button says piece', (tester) async {
      await open(tester, settings: const Settings(wording: Wording.songs));
      await press(tester, 'Export songs');
      expect(find.text('Export songs'), findsOneWidget);
      await press(tester, 'Select none');
      await press(tester, 'Andantino');
      expect(find.text('Export 1 song'), findsOneWidget);
    });

    testWidgets('without a place to save to, it stays open', (tester) async {
      final (_, files) = await open(tester);
      files.isCancelled = true;
      await press(tester, 'Export pieces');
      await press(tester, 'Export 9 pieces');
      expect(find.text('9 selected'), findsOneWidget);
    });

    testWidgets('it says when the file could not be saved', (tester) async {
      final (_, files) = await open(tester);
      files.isBroken = true;
      await press(tester, 'Export pieces');
      await press(tester, 'Export 9 pieces');
      expect(find.text('The pieces could not be saved'), findsOneWidget);
      expect(find.text('9 selected'), findsOneWidget);
    });
  });

  group('Import', () {
    testWidgets('pieces are added, and take the place of those with their '
        'name', (tester) async {
      final (engine, _) = await open(
        tester,
        toOpen: fileWith(['Nocturne', 'Andantino']),
      );
      await press(tester, 'Import pieces');
      expect(find.text('2 selected'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Andantino, Replaces yours'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Nocturne'), findsOneWidget);

      await press(tester, 'Import 2 pieces');
      expect(find.text('Settings'), findsOneWidget);
      expect(pieceNamed(tester, 'Andantino').section.label, 'Theirs');
      expect(pieceNamed(tester, 'Nocturne').section.label, 'Theirs');
      expect(libraryOf(tester).pieces, hasLength(10));
      expect(libraryOf(tester).patterns.single.name, 'Swing');
      expect(engine.commands, isEmpty);
    });

    testWidgets('pieces that are not chosen stay as they are', (tester) async {
      await open(tester, toOpen: fileWith(['Nocturne', 'Andantino']));
      await press(tester, 'Import pieces');
      await press(tester, 'Andantino, Replaces yours');
      await press(tester, 'Import 1 piece');
      expect(pieceNamed(tester, 'Andantino').section.label, isNot('Theirs'));
      expect(pieceNamed(tester, 'Nocturne').section.label, 'Theirs');
    });

    testWidgets('the open piece plays as imported from the next bar', (
      tester,
    ) async {
      final (engine, _) = await open(tester, toOpen: fileWith(['16th 4/4']));
      await press(tester, 'Import pieces');
      await press(tester, 'Import 1 piece');
      expect(engine.commands, ['section Theirs']);
    });

    testWidgets('while the speed trainer runs, the open piece stays as it is', (
      tester,
    ) async {
      final (engine, _) = await open(
        tester,
        toOpen: fileWith(['16th 4/4', 'Nocturne']),
      );
      await press(tester, 'Close');
      await pressText(tester, 'Speed');
      await pressText(tester, 'Start');
      await press(tester, 'Settings');
      engine.commands.clear();

      await press(tester, 'Import pieces');
      expect(find.text('1 selected'), findsOneWidget);
      await press(tester, '16th 4/4, Replaces yours');
      await press(tester, 'Select all');
      await press(tester, 'Import 1 piece');
      expect(pieceNamed(tester, '16th 4/4').section.label, isNot('Theirs'));
      expect(pieceNamed(tester, 'Nocturne').section.label, 'Theirs');
      expect(engine.commands, isEmpty);
    });

    testWidgets('without a file, Settings stays', (tester) async {
      await open(tester);
      await press(tester, 'Import pieces');
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('it says what is wrong with a file', (tester) async {
      final (_, files) = await open(tester);
      for (final (file, problem) in [
        ('{"nothing": 1}', null),
        ('Dear diary', 'This is not a file with pieces'),
        (null, 'The file could not be read'),
      ]) {
        files
          ..toOpen = file
          ..isBroken = file == null;
        await press(tester, 'Import pieces');
        expect(find.text('No pieces in this file'), findsOneWidget);
        expect(find.text('0 selected'), findsOneWidget);
        if (problem != null) expect(find.text(problem), findsOneWidget);
        await press(tester, 'Close');
      }
    });

    testWidgets('it names what could not be read', (tester) async {
      final json = jsonDecode(fileWith(['Nocturne'])) as Map<String, Object?>;
      (json['pieces']! as List<Object?>).add({'name': 'Broken'});
      await open(tester, toOpen: jsonEncode(json));
      await press(tester, 'Import pieces');
      expect(
        find.text('Could not be read: a piece without a name'),
        findsOneWidget,
      );
      expect(find.text('1 selected'), findsOneWidget);
    });
  });
}
