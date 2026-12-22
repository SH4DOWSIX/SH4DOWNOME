import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/background_play.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/library_editor.dart';
import 'package:sh4downome/data/library_store.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/data/piece_files.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/data/settings_editor.dart';
import 'package:sh4downome/data/settings_store.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/window_frame.dart';

import 'fake_engine.dart';

const narrowWindow = Size(390, 844);
const wideWindow = Size(1180, 800);

/// The owner's phone, in points, turned on its side.
const phoneOnItsSide = Size(924, 424);

const _sixteenth = Note(
  value: NoteValue.sixteenth,
  isDotted: false,
  stroke: Stroke.normal,
);
const sixteenths = [_sixteenth, _sixteenth, _sixteenth, _sixteenth];

/// The piece in the approved designs.
final designPiece = Piece(
  name: '16th 4/4',
  sections: [
    for (final (label, bpm) in const [
      ('Section 1', 43),
      ('Section 2', 118),
      ('Section 3', 116),
      ('Section 4', 114),
      ('Section 5', 112),
      ('Kinda Okay', 110),
      ('Section 7', 108),
      ('Section 8', 106),
    ])
      sectionWith(label: label, bpm: bpm, notes: sixteenths),
  ],
);

/// The pieces in the approved designs. The last one has its last section chosen.
final designLibrary = Library(
  pieces: [
    designPiece,
    for (final (name, sections) in const [
      ('4th 4/4', 1),
      ('8th 4/4', 1),
      ('A Time of Wonder', 5),
      ('Ancora 4/4', 1),
      ('Ancora 6/8', 1),
      ('Andantino', 11),
      ('Arpeggios Practice Eighths', 1),
    ])
      Piece(
        name: name,
        sections: [
          for (var number = 1; number <= sections; number++)
            sectionWith(label: '$name $number'),
        ],
      ),
    Piece(
      name: 'Arpeggios Practice Quarter Notes',
      sections: [
        for (var number = 1; number <= 30; number++)
          sectionWith(label: 'Section $number'),
        sectionWith(label: 'Last one'),
      ],
      selected: 30,
    ),
  ],
);

/// Remembers what was saved.
class FakeStore implements LibraryStore {
  final saved = <Library>[];

  /// As when the disk is full.
  var isBroken = false;

  @override
  Future<void> save(Library library) async {
    if (isBroken) throw const FileSystemException();
    saved.add(library);
  }
}

/// Remembers what was saved.
class FakeSettingsStore implements SettingsStore {
  final saved = <Settings>[];

  /// As when the disk is full.
  var isBroken = false;

  @override
  Future<void> save(Settings settings) async {
    if (isBroken) throw const FileSystemException();
    saved.add(settings);
  }
}

/// Remembers what was exported, and gives what a test puts in it to import.
class FakePieceFiles implements PieceFiles {
  /// What was saved, by the name that was suggested.
  final saved = <String, String>{};

  /// What the next file to import holds. Null as when none is chosen.
  String? toOpen;

  /// As when no place to save to is chosen.
  var isCancelled = false;

  /// As when the disk is full, or the file cannot be read.
  var isBroken = false;

  @override
  Future<bool> save(String text, {required String suggestedName}) async {
    if (isBroken) throw const FileSystemException();
    if (isCancelled) return false;
    saved[suggestedName] = text;
    return true;
  }

  @override
  Future<String?> open() async {
    if (isBroken) throw const FileSystemException();
    return toOpen;
  }
}

/// Remembers what playback in the background was told, as `play <piece>, <section>` and `end`.
class FakeBackgroundPlay implements BackgroundPlay {
  final told = <String>[];

  @override
  void play({required String piece, required String section}) =>
      told.add('play $piece, $section');

  @override
  void end() => told.add('end');
}

/// Opens a window of the app at this size, with this piece or these pieces, and anything else that
/// [overrides] says.
Future<void> openApp(
  WidgetTester tester,
  FakeEngine engine, {
  Widget app = const MainWindow(),
  Size size = narrowWindow,
  Piece? piece,
  Library? library,
  String? problem,
  FakeStore? store,
  Settings settings = const Settings(),
  FakeSettingsStore? settingsStore,
  FakePieceFiles? pieceFiles,
  FakeBackgroundPlay? background,
  bool hasOwnWindows = true,
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        engineProvider.overrideWithValue(engine),
        libraryStoreProvider.overrideWithValue(store ?? FakeStore()),
        settingsStoreProvider.overrideWithValue(
          settingsStore ?? FakeSettingsStore(),
        ),
        loadedSettingsProvider.overrideWithValue(LoadedSettings(settings)),
        pieceFilesProvider.overrideWithValue(pieceFiles ?? FakePieceFiles()),
        backgroundPlayProvider.overrideWithValue(
          background ?? FakeBackgroundPlay(),
        ),
        hasOwnWindowsProvider.overrideWithValue(hasOwnWindows),
        loadedLibraryProvider.overrideWithValue(
          LoadedLibrary(
            library ??
                (piece == null ? Library.empty : Library(pieces: [piece])),
            problem,
          ),
        ),
        ...overrides,
      ],
      child: app,
    ),
  );
  await tester.pump();
  await tester.pump();
}
