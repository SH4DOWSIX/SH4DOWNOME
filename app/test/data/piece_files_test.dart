import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/data/piece_file.dart';
import 'package:sh4downome/data/piece_files.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';
import '../support/real_engine.dart';

void main() {
  late final Engine engine;
  setUpAll(() async => engine = await loadRealEngine());

  const swing = SavedPattern(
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

  test('exported pieces are read back as they were', () {
    final other = Piece(
      name: 'Nocturne',
      sections: [sectionWith(label: 'Slow', bpm: 52, beats: 3)],
    );
    final text = writeExportFile([designPiece.select(5), other], [swing]);
    final found = readExportedPieces(text, engine);
    expect(found.unreadable, isEmpty);
    expect(found.openName, isNull);
    expect(writeExportFile(found.pieces, found.patterns), text);
    expect(found.pieces.first.section.label, 'Kinda Okay');
  });

  test('a backup of the Qt app is read as its pieces are', () {
    final text = jsonEncode({
      'presets': {
        'From Qt': {
          'sections': [
            {'label': 'A', 'tempo': 77, 'numerator': 3, 'denominator': 4},
          ],
        },
      },
      'customPatterns': <Object?>[],
    });
    final found = readExportedPieces(text, engine);
    expect(found.pieces.single.name, 'From Qt');
    expect(found.pieces.single.section.bpm, 77);
  });

  test('a file that holds no pieces is said to be one', () {
    for (final text in ['', 'not json', '[1, 2]', '"pieces"']) {
      expect(
        () => readExportedPieces(text, engine),
        throwsFormatException,
        reason: text,
      );
    }
    expect(readExportedPieces('{"other": 1}', engine).pieces, isEmpty);
  });

  group("Android's own screen to save to", () {
    const files = AndroidFiles();
    const channel = MethodChannel('sh4downome/files');
    late List<MethodCall> asked;

    void answer(Object? Function() answer) {
      asked = [];
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            asked.add(call);
            return answer();
          });
    }

    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    test('is given the text, and a name that says it is JSON', () async {
      answer(() => true);
      expect(
        await files.save('{}', suggestedName: 'SH4DOWNOME pieces'),
        isTrue,
      );
      expect(asked.single.method, 'save');
      expect(asked.single.arguments, {
        'name': 'SH4DOWNOME pieces.json',
        'text': '{}',
      });
    });

    test('saves nothing when no place is chosen', () async {
      answer(() => false);
      expect(await files.save('{}', suggestedName: 'x'), isFalse);
    });

    test('says so when the file could not be written', () async {
      answer(() => throw PlatformException(code: 'unsaved'));
      expect(
        files.save('{}', suggestedName: 'x'),
        throwsA(isA<PlatformException>()),
      );
    });
  });
}
