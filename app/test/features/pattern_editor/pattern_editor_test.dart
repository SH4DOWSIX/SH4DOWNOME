import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart';
import 'package:sh4downome/features/pattern_editor/pattern_editor_screen.dart';
import 'package:sh4downome/features/pattern_editor/score.dart';
import 'package:sh4downome/features/rhythm/rhythm_screen.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';
import '../../support/real_engine.dart';

void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  Finder labelled(Pattern label) => find.bySemanticsLabel(label).last;

  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.ensureVisible(labelled(label));
    await tester.tap(labelled(label));
    await tester.pumpAndSettle();
  }

  final myPattern = SavedPattern(
    name: 'My pattern',
    notes: [
      written(NoteValue.eighth, stroke: Stroke.accent),
      written(NoteValue.quarter),
    ],
  );

  /// While playing, the music is redrawn at every frame, so it never settles.
  Future<void> pressWhilePlaying(WidgetTester tester, String label) async {
    await tester.tap(labelled(label));
    await tester.pump();
    await tester.pump();
  }

  Section playing(FakeEngine engine) => engine.status.section!;

  /// Opens Rhythm at its Subdivision tab.
  Future<(FakeEngine, FakeStore)> open(
    WidgetTester tester, {
    Section? section,
    Size size = narrowWindow,
  }) async {
    final chosen = section ?? designPiece.section;
    final engine = FakeEngine(
      status: statusWith(section: chosen),
      music: music,
    );
    final store = FakeStore();
    await openApp(
      tester,
      engine,
      size: size,
      store: store,
      library: Library(
        pieces: [
          Piece(name: 'Piece', sections: [chosen]),
        ],
        patterns: [myPattern],
      ),
    );
    await press(tester, RegExp('^Time: '));
    await press(tester, 'Subdivision');
    return (engine, store);
  }

  Future<FakeEngine> openNew(WidgetTester tester) async {
    final (engine, _) = await open(tester);
    await press(tester, 'New pattern');
    return engine;
  }

  Future<FakeEngine> openEdit(WidgetTester tester) async {
    final (engine, _) = await open(
      tester,
      section: designPiece.section.copyWith(
        notes: myPattern.notes,
        isCustom: true,
      ),
    );
    await press(tester, 'Edit');
    return engine;
  }

  bool isShown(Finder finder) => finder.evaluate().isNotEmpty;

  testWidgets('a new pattern is written, heard and saved', (tester) async {
    final (engine, store) = await open(tester);
    await press(tester, 'New pattern');
    expect(find.text('New pattern'), findsOneWidget);

    // Nothing to save yet.
    await press(tester, 'Save');
    expect(isShown(find.byType(PatternEditorScreen)), isTrue);

    await press(tester, 'Add eighth note');
    await press(tester, '16th note');
    await press(tester, 'Add 16th note');
    await press(tester, 'Add 16th note');
    expect(playing(engine).isCustom, isTrue);
    expect(playing(engine).notes.map((note) => note.value), [
      NoteValue.eighth,
      NoteValue.sixteenth,
      NoteValue.sixteenth,
    ]);
    expect(find.text('1 beat', findRichText: true), findsOneWidget);

    await press(tester, 'Save');
    expect(isShown(find.byType(PatternEditorScreen)), isFalse);
    // Rhythm is still open, at the new pattern.
    expect(isShown(find.byType(RhythmScreen)), isTrue);
    expect(
      tester.getSemantics(labelled('Custom Pattern')),
      isSemantics(isToggled: true),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(store.saved.last.patterns.last.name, 'Custom Pattern');
  });

  testWidgets('X puts back what played, and Rhythm can still undo', (
    tester,
  ) async {
    final (engine, _) = await open(tester);
    final before = playing(engine);
    await press(tester, 'Eighths');
    await press(tester, 'New pattern');
    await press(tester, 'Add eighth note');
    expect(playing(engine).isCustom, isTrue);

    await press(tester, 'Close');
    expect(isShown(find.byType(PatternEditorScreen)), isFalse);
    expect(playing(engine).notes, equalNotes(2, NoteValue.eighth));

    await press(tester, 'Close');
    expect(isShown(find.byType(RhythmScreen)), isFalse);
    expect(playing(engine).notes, before.notes);
  });

  testWidgets('Escape closes the editor, then Rhythm', (tester) async {
    await openNew(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(isShown(find.byType(PatternEditorScreen)), isFalse);
    expect(isShown(find.byType(RhythmScreen)), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(isShown(find.byType(RhythmScreen)), isFalse);
  });

  testWidgets('Edit changes a saved pattern', (tester) async {
    final engine = await openEdit(tester);
    expect(find.text('Edit pattern'), findsOneWidget);
    expect(find.text('My pattern'), findsOneWidget);
    expect(find.text('11/2 beats', findRichText: true), findsOneWidget);

    await press(tester, RegExp('^Note 2: quarter note'));
    expect(find.text('Change note 2'), findsOneWidget);
    await press(tester, 'Rest');
    expect(playing(engine).notes.last.stroke, Stroke.rest);
    await press(tester, 'Save');
    expect(isShown(find.byType(PatternEditorScreen)), isFalse);
  });

  testWidgets('the name can be changed, but not to a taken one', (
    tester,
  ) async {
    await openNew(tester);
    await press(tester, 'Pattern name: Custom Pattern');
    await tester.enterText(find.byType(EditableText), 'My pattern');
    await press(tester, 'Rename');
    expect(
      find.text('There is already a pattern with this name.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(EditableText), 'Groove');
    await press(tester, 'Rename');
    expect(find.text('Groove'), findsOneWidget);
  });

  testWidgets('a note is chosen by pressing it, and let go elsewhere', (
    tester,
  ) async {
    await openEdit(tester);
    await press(tester, RegExp('^Note 1: eighth note, accented'));
    expect(find.text('Change note 1'), findsOneWidget);
    expect(find.text('Insert after'), findsOneWidget);

    // Below the music, where there are no notes.
    await tester.tapAt(
      tester.getBottomLeft(find.byType(Score)) + const Offset(20, -20),
    );
    await tester.pumpAndSettle();
    expect(find.text('Next note'), findsOneWidget);
    expect(find.text('Add eighth note'), findsOneWidget);
  });

  testWidgets('Insert after, Remove, Done, Undo and Clear', (tester) async {
    final engine = await openEdit(tester);
    List<NoteValue> values() => [
      for (final note in playing(engine).notes) note.value,
    ];
    await press(tester, RegExp('^Note 1: '));
    await press(tester, 'Insert after');
    expect(values(), [NoteValue.eighth, NoteValue.eighth, NoteValue.quarter]);
    expect(find.text('Change note 2'), findsOneWidget);
    await press(tester, 'Remove');
    expect(values(), [NoteValue.eighth, NoteValue.quarter]);
    expect(find.text('Next note'), findsOneWidget);

    await press(tester, RegExp('^Note 2: '));
    await press(tester, 'Done');
    expect(find.text('Next note'), findsOneWidget);

    await press(tester, 'Clear');
    expect(find.text('Choose a note below, then tap Add.'), findsOneWidget);
    expect(find.text('0 beats', findRichText: true), findsOneWidget);
    await press(tester, 'Undo');
    expect(find.text('11/2 beats', findRichText: true), findsOneWidget);
  });

  testWidgets('common rhythms are added in one press', (tester) async {
    final engine = await openNew(tester);
    await press(tester, 'Add eighth triplet');
    await press(tester, 'Add dotted eighth and 16th');
    expect(playing(engine).notes, [
      ...equalNotes(3, NoteValue.eighth, tuplet: 3),
      written(NoteValue.eighth, isDotted: true),
      written(NoteValue.sixteenth),
    ]);
  });

  testWidgets('choices that do not fit the note cannot be pressed', (
    tester,
  ) async {
    await openNew(tester);
    bool isEnabled(String label) => tester
        .getSemantics(labelled(label))
        .getSemanticsData()
        .flagsCollection
        .isEnabled
        .toBoolOrNull()!;
    await press(tester, '64th note');
    expect(isEnabled('Dotted'), isFalse);
    expect(isEnabled('Tuplet of 3'), isTrue);
    expect(isEnabled('No tuplet'), isTrue);
    await press(tester, 'whole note');
    expect(isEnabled('Dotted'), isTrue);
    expect(isEnabled('Tuplet of 3'), isFalse);
    // With a quarter-note beat, five in a beat are 16ths and nine are 32nds
    await press(tester, '16th note');
    expect(isEnabled('Tuplet of 5'), isTrue);
    expect(isEnabled('Tuplet of 9'), isFalse);
    await press(tester, '32nd note');
    expect(isEnabled('Tuplet of 9'), isTrue);
    await press(tester, 'Rest');
    expect(isEnabled('Accent'), isFalse);
    expect(find.text('Add 32nd rest'), findsOneWidget);
  });

  testWidgets('Play pattern is Start, and the note heard is shown', (
    tester,
  ) async {
    final engine = await openEdit(tester);
    expect(tester.widget<Score>(find.byType(Score)).showsCursor, isTrue);
    await pressWhilePlaying(tester, 'Play pattern');
    expect(engine.commands.last, 'start');
    expect(find.text('Stop'), findsOneWidget);
    expect(tester.widget<Score>(find.byType(Score)).showsCursor, isFalse);

    engine
      ..time = 1000
      ..report(beatAt(1000, note: 1, barId: engine.status.barId));
    await tester.pump();
    await tester.pump();
    expect(tester.widget<Score>(find.byType(Score)).heard, 1);

    await pressWhilePlaying(tester, 'Stop');
    expect(engine.commands.last, 'stop');
    expect(find.text('Play pattern'), findsOneWidget);
  });

  testWidgets('added notes come into view', (tester) async {
    await openNew(tester);
    for (var press = 0; press < 12; press++) {
      await tester.tap(labelled('Add four 16ths'));
      await tester.pumpAndSettle();
    }
    final scroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(Score),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scroll.position.pixels, greaterThan(0));
    expect(scroll.position.pixels, scroll.position.maxScrollExtent);
  });

  testWidgets('in a wide window, everything fits', (tester) async {
    await open(tester, size: wideWindow);
    await press(tester, 'New pattern');
    expect(tester.takeException(), isNull);
    await press(tester, 'Add four 16ths');
    expect(tester.takeException(), isNull);
  });

  for (final textScale in [1.0, 1.5]) {
    testWidgets('everything fits a low window, with text of $textScale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await open(tester, size: const Size(360, 520));
      await press(tester, 'New pattern');
      expect(tester.takeException(), isNull);
      await press(tester, 'Add four 16ths');
      expect(tester.takeException(), isNull);
    });
  }
}
