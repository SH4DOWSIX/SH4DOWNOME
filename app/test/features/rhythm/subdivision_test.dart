import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/features/rhythm/rhythm_screen.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart' as samples;
import 'package:sh4downome/shared/dial/dial.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';
import '../../support/real_engine.dart';

void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.ensureVisible(find.bySemanticsLabel(label).last);
    await tester.tap(find.bySemanticsLabel(label).last);
    await tester.pump();
    await tester.pump();
  }

  const ratio = Polyrhythm(main: 3, secondary: 2, isPerBeat: true);
  final myPattern = SavedPattern(
    name: 'My pattern',
    notes: [
      samples.written(NoteValue.eighth, stroke: Stroke.accent),
      samples.written(NoteValue.quarter),
    ],
  );

  Future<FakeEngine> open(
    WidgetTester tester, {
    Section? section,
    FakeStore? store,
    List<SavedPattern>? patterns,
  }) async {
    final chosen = section ?? designPiece.section;
    final engine = FakeEngine(
      status: statusWith(section: chosen),
      music: music,
    );
    await openApp(
      tester,
      engine,
      store: store,
      library: Library(
        pieces: [
          Piece(name: 'Piece', sections: [chosen]),
        ],
        patterns: patterns ?? [myPattern],
      ),
    );
    // With a polyrhythm, its ratio opens Rhythm.
    if (chosen.polyrhythm case final polyrhythm?) {
      await press(tester, 'Polyrhythm: ${polyrhythm.ratio}');
    }
    await press(tester, 'Subdivision');
    return engine;
  }

  Section playing(FakeEngine engine) => engine.status.section!;
  List<Stroke> strokes(FakeEngine engine) => [
    for (final note in playing(engine).notes) note.stroke,
  ];
  const normal = Stroke.normal;
  const rest = Stroke.rest;

  testWidgets('a subdivision is heard straight away', (tester) async {
    final engine = await open(tester);
    await press(tester, 'Eighth triplets');
    expect(engine.commands, ['rhythm 4/4']);
    expect(playing(engine).notes, hasLength(3));
    expect(playing(engine).accents, designPiece.section.accents);
    await press(tester, 'Composite');
    await press(tester, 'Dotted 8th, 16th');
    expect(playing(engine).notes.first.isDotted, isTrue);
  });

  testWidgets('beats are accented without waiting for the next bar', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'Accent beat 3');
    await press(tester, 'Accent beat 1');
    expect(engine.commands, ['accents 1010', 'accents 0010']);
  });

  testWidgets('silenced notes stay so until another subdivision', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'Silence note 2');
    expect(strokes(engine), [normal, rest, normal, normal]);
    await press(tester, 'Sixteenths');
    expect(strokes(engine), [normal, rest, normal, normal]);
    await press(tester, 'Silence note 2');
    expect(strokes(engine), [normal, normal, normal, normal]);
  });

  testWidgets('pressing the ring accents, and pressing a tick silences', (
    tester,
  ) async {
    final engine = await open(tester);
    final middle = tester.getCenter(find.byType(Dial));
    await tester.tapAt(middle + const Offset(70, 70));
    await tester.pump();
    expect(engine.commands, ['accents 1100']);
    // The seventh sixteenth, a bit after a quarter of the turn. It is the third of its beat.
    await tester.tapAt(middle + const Offset(58, 54));
    await tester.pump();
    expect(strokes(engine), [normal, normal, rest, normal]);
    await tester.tapAt(middle);
    await tester.pump();
    expect(engine.commands, hasLength(2), reason: 'nothing in the middle');
  });

  testWidgets('in 6/8 there are two beats, and other subdivisions', (
    tester,
  ) async {
    final engine = await open(
      tester,
      section: designPiece.section.copyWith(
        timeTop: 6,
        timeBottom: 8,
        notes: samples.equalNotes(3, NoteValue.eighth),
      ),
    );
    expect(find.bySemanticsLabel('Accent beat 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Accent beat 3'), findsNothing);
    await press(tester, 'Tuplets');
    await press(tester, 'Duplets');
    expect(
      playing(engine).notes,
      samples.equalNotes(2, NoteValue.eighth, tuplet: 2),
    );
  });

  testWidgets('a custom pattern has its own accents and rests', (tester) async {
    final engine = await open(tester);
    await press(tester, 'Custom');
    expect(find.text('Edit'), findsNothing);
    await press(tester, 'My pattern');
    expect(playing(engine).isCustom, isTrue);
    expect(playing(engine).notes, myPattern.notes);
    expect(find.text('Accent a beat'), findsNothing);
    expect(find.text('Silence a note'), findsNothing);
    expect(find.text('Edit'), findsOneWidget);
  });

  testWidgets('a pattern not written for the beat cannot be chosen', (
    tester,
  ) async {
    // Eighth duplets fill a dotted-quarter beat, as in 6/8, and are not written in 4/4.
    final duplets = SavedPattern(
      name: 'Duplets',
      notes: samples.equalNotes(2, NoteValue.eighth, tuplet: 2),
    );
    final engine = await open(tester, patterns: [duplets]);
    await press(tester, 'Custom');
    final before = playing(engine).notes;
    await press(tester, 'Duplets');
    expect(playing(engine).notes, before);
    expect(playing(engine).isCustom, isFalse);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Duplets').last)
          .getSemanticsData()
          .flagsCollection
          .isEnabled
          .toBoolOrNull(),
      isFalse,
    );
  });

  testWidgets('the same pattern can be chosen in 6/8', (tester) async {
    final duplets = SavedPattern(
      name: 'Duplets',
      notes: samples.equalNotes(2, NoteValue.eighth, tuplet: 2),
    );
    final engine = await open(
      tester,
      section: designPiece.section.copyWith(
        timeTop: 6,
        timeBottom: 8,
        accents: [true, false],
        notes: samples.equalNotes(3, NoteValue.eighth),
      ),
      patterns: [duplets],
    );
    await press(tester, 'Custom');
    await press(tester, 'Duplets');
    expect(playing(engine).notes, duplets.notes);
  });

  testWidgets('a deleted pattern stays in the sections that use it', (
    tester,
  ) async {
    final store = FakeStore();
    final engine = await open(tester, store: store);
    await press(tester, 'Custom');
    await press(tester, 'My pattern');
    await press(tester, 'Delete');
    expect(find.text('Delete “My pattern”?'), findsOneWidget);
    await press(tester, 'Delete');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('My pattern'), findsNothing);
    expect(store.saved.last.patterns, isEmpty);
    expect(playing(engine).notes, myPattern.notes);
  });

  testWidgets('a subdivision takes over from a polyrhythm', (tester) async {
    final engine = await open(
      tester,
      section: designPiece.section.withPolyrhythm(ratio),
    );
    expect(
      find.descendant(
        of: find.byType(RhythmScreen),
        matching: find.text('3:2'),
      ),
      findsOneWidget,
    );
    expect(find.text('Silence a note'), findsNothing);
    await press(tester, 'Sixteenths');
    expect(playing(engine).polyrhythm, isNull);
    expect(find.text('Silence a note'), findsOneWidget);
  });

  testWidgets('it opens with the group that is used', (tester) async {
    await open(
      tester,
      section: designPiece.section.copyWith(
        notes: samples.equalNotes(5, NoteValue.sixteenth, tuplet: 5),
      ),
    );
    expect(find.text('Septuplets'), findsOneWidget);
  });

  testWidgets('Close puts accents and notes back', (tester) async {
    final engine = await open(tester);
    await press(tester, 'Accent beat 2');
    await press(tester, 'Close');
    expect(playing(engine).accents, designPiece.section.accents);
  });
}
