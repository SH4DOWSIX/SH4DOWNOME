import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';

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

  Future<FakeEngine> open(WidgetTester tester, {Section? section}) async {
    final chosen = section ?? designPiece.section;
    final engine = FakeEngine(
      status: statusWith(section: chosen),
      music: music,
    );
    await openApp(
      tester,
      engine,
      piece: Piece(name: 'Piece', sections: [chosen]),
    );
    await press(tester, 'Time: 4/4');
    await press(tester, 'Polyrhythm');
    return engine;
  }

  Polyrhythm? playing(FakeEngine engine) => engine.status.section!.polyrhythm;
  const fiveFour = Polyrhythm(main: 5, secondary: 4, isPerBeat: false);

  testWidgets('it switches on with 3:2 in each beat', (tester) async {
    final engine = await open(tester);
    expect(find.text('Off'), findsWidgets);
    await press(tester, 'Polyrhythm');
    expect(
      playing(engine),
      const Polyrhythm(main: 3, secondary: 2, isPerBeat: true),
    );
    expect(find.text('3:2'), findsWidgets);
  });

  testWidgets('a change of ratio is heard, and switches it on', (tester) async {
    final engine = await open(tester);
    await press(tester, '5:4');
    await press(tester, 'Whole bar');
    expect(playing(engine), fiveFour);
    await press(tester, 'More: Against');
    await press(tester, 'Less: Main beats');
    expect(playing(engine)?.secondary, 5);
    expect(playing(engine)?.main, 4);
  });

  testWidgets('switched off and on again, it has the same ratio', (
    tester,
  ) async {
    final engine = await open(
      tester,
      section: designPiece.section.withPolyrhythm(fiveFour),
    );
    await press(tester, 'Polyrhythm');
    expect(playing(engine), isNull);
    expect(find.text('5'), findsOneWidget, reason: 'the ratio still shows');
    await press(tester, 'Done');
    await press(tester, 'Polyrhythm: Off');
    expect(playing(engine), fiveFour);
  });

  testWidgets('the numbers stay from 2 to 16', (tester) async {
    final engine = await open(tester);
    await press(tester, 'Main beats: 3, type a value');
    await tester.enterText(find.byType(EditableText), '40');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(playing(engine)?.main, 16);
  });

  testWidgets('Close takes a new polyrhythm away again', (tester) async {
    final engine = await open(tester);
    await press(tester, '7:4');
    await press(tester, 'Close');
    expect(playing(engine), isNull);
    expect(engine.status.section?.notes, sixteenths);
  });

  testWidgets('while the speed trainer runs, it cannot be changed', (
    tester,
  ) async {
    final engine = await open(
      tester,
      section: designPiece.section.withPolyrhythm(fiveFour),
    );
    engine.start(
      const Practice(
        hasCountIn: false,
        speedTrainer: SpeedTrainer(barsPerStep: 4, stepBpm: 2, highestBpm: 99),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('7:4'), warnIfMissed: false);
    await tester.pump();
    expect(playing(engine), fiveFour);
    await press(tester, 'Subdivision');
    await tester.tap(find.text('Eighths'), warnIfMissed: false);
    await tester.pump();
    expect(playing(engine), fiveFour);
    await press(tester, 'Time');
    await press(tester, '3/4');
    expect(engine.status.section?.timeTop, 3, reason: 'as in the Qt app');
  });
}
