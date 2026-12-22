import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/dial/dial.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';
import '../../support/real_engine.dart';

void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.tap(find.bySemanticsLabel(label).last);
    await tester.pump();
    await tester.pump();
  }

  Future<FakeEngine> open(
    WidgetTester tester, {
    Size size = narrowWindow,
    FakeStore? store,
  }) async {
    final engine = FakeEngine(
      status: statusWith(section: designPiece.section),
      music: music,
    );
    await openApp(tester, engine, size: size, piece: designPiece, store: store);
    await press(tester, 'Time: 4/4');
    return engine;
  }

  Section playing(FakeEngine engine) => engine.status.section!;
  String timeOf(FakeEngine engine) =>
      '${playing(engine).timeTop}/${playing(engine).timeBottom}';

  testWidgets('a common time signature is heard straight away', (tester) async {
    final engine = await open(tester);
    await press(tester, '3/4');
    expect(engine.commands, ['rhythm 3/4']);
    expect(playing(engine).notes, sixteenths);
    expect(playing(engine).accents, [false, false, false]);
    expect(tester.widget<Dial>(find.byType(Dial)).bar.length, 3);

    await press(tester, '3/4');
    expect(engine.commands, hasLength(1), reason: 'nothing changed');
  });

  testWidgets('both numbers go up and down as far as they can', (tester) async {
    final engine = await open(tester);
    await press(tester, 'More: Beats per bar');
    expect(timeOf(engine), '5/4');
    await press(tester, 'More: Note value');
    expect(timeOf(engine), '5/8');
    await press(tester, 'More: Note value');
    await press(tester, 'More: Note value');
    expect(timeOf(engine), '5/16');
    await press(tester, 'Less: Note value');
    expect(timeOf(engine), '5/8');
  });

  testWidgets('a typed note value becomes the nearest there is', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'Note value: 4, type a value');
    await tester.enterText(find.byType(EditableText), '9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(timeOf(engine), '4/8');
  });

  testWidgets('going past 6/8 keeps the subdivision of simple time', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'More: Beats per bar');
    await press(tester, 'More: Note value');
    await press(tester, 'More: Beats per bar');
    expect(timeOf(engine), '6/8');
    expect(playing(engine).notes, const [
      Note(value: NoteValue.quarter, isDotted: true, stroke: Stroke.normal),
    ]);
    await press(tester, 'More: Beats per bar');
    expect(timeOf(engine), '7/8');
    // Still sixteenths, two to each eighth-note beat
    expect(playing(engine).notes, sixteenths.take(2));
  });

  testWidgets('sixteenths stay sixteenths with another beat note', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'More: Note value');
    expect(timeOf(engine), '4/8');
    // Two to each eighth-note beat
    expect(playing(engine).notes, sixteenths.take(2));
    await press(tester, 'Less: Note value');
    await press(tester, 'Less: Note value');
    expect(timeOf(engine), '4/2');
    // A half-note beat has no subdivision of 16ths, so it is the beat
    expect(playing(engine).notes, const [
      Note(value: NoteValue.half, isDotted: false, stroke: Stroke.normal),
    ]);
    await press(tester, 'More: Note value');
    expect(timeOf(engine), '4/4');
    expect(playing(engine).notes, sixteenths);
  });

  for (final way in ['Close', 'Escape']) {
    testWidgets('$way puts the rhythm back, but not the tempo', (tester) async {
      final engine = await open(tester, size: wideWindow);
      await press(tester, '6/8');
      await press(tester, 'Tempo: 43, type a value');
      await tester.enterText(find.byType(EditableText), '60');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      if (way == 'Close') {
        await press(tester, 'Close');
      } else {
        await press(tester, 'Beats per bar: 6, type a value');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(find.text('Rhythm'), findsOneWidget, reason: 'only typing ends');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
      }
      expect(find.text('Rhythm'), findsNothing);
      expect(timeOf(engine), '4/4');
      expect(playing(engine).accents, designPiece.section.accents);
      expect(playing(engine).notes, sixteenths);
      expect(playing(engine).bpm, 60);
    });
  }

  testWidgets('without a change, there is nothing to put back', (tester) async {
    final engine = await open(tester);
    await press(tester, 'Close');
    expect(engine.commands, isEmpty);
  });

  testWidgets('Done keeps and saves it', (tester) async {
    final store = FakeStore();
    final engine = await open(tester, store: store);
    await press(tester, '5/4');
    await press(tester, 'Done');
    expect(find.text('Rhythm'), findsNothing);
    expect(engine.commands, ['rhythm 5/4']);
    await tester.pump(const Duration(seconds: 1));
    final Library(piece: saved) = store.saved.last;
    expect(saved.section.timeTop, 5);
  });

  testWidgets('in a wide window, the corners change the tab', (tester) async {
    await open(tester, size: wideWindow);
    await press(tester, 'Polyrhythm');
    expect(find.text('Common'), findsNothing);
    await press(tester, 'Time: 4/4');
    expect(find.text('Common'), findsOneWidget);
  });

  testWidgets('the dial follows what is heard, once the bars are alike', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'Done');
    await press(tester, 'Start');
    await press(tester, 'Time: 4/4');
    engine
      ..report(beatAt(1000, note: 5))
      ..time = 1000;
    await tester.pump();
    await tester.pump();
    Dial dial() => tester.widget(find.byType(Dial));
    expect((dial().beat, dial().note), (1, 5));
    await press(tester, '5/4');
    expect((dial().beat, dial().note, dial().bar.length), (0, 0, 5));
  });
}
