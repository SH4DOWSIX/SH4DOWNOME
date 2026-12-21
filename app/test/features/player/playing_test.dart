import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/dial/dial.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

void main() {
  Future<void> press(WidgetTester tester, Finder button) async {
    await tester.tap(button);
    await tester.pump();
    await tester.pump();
  }

  Dial dial(WidgetTester tester) => tester.widget(find.byType(Dial));

  testWidgets('the button starts and stops', (tester) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    await press(tester, find.text('Start'));
    await press(tester, find.text('Stop'));
    expect(engine.commands, ['start', 'stop']);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets(
    'the dial moves on when a beat is heard, not when it is reported',
    (tester) async {
      final engine = FakeEngine(status: statusWith(isPlaying: true));
      await openApp(tester, engine);
      engine
        ..report(beatAt(1000, note: 0))
        ..report(beatAt(501000, note: 1));
      engine.time = 1000;
      await tester.pump();
      await tester.pump();
      expect(dial(tester).beat, 0);

      engine.time = 501000;
      await tester.pump();
      await tester.pump();
      expect(dial(tester).beat, 1);

      await press(tester, find.text('Stop'));
      expect(dial(tester).beat, 0);
    },
  );

  testWidgets('no frames are drawn while stopped', (tester) async {
    await openApp(tester, FakeEngine());
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('taps set the tempo, and playback goes on after the last', (
    tester,
  ) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    await press(tester, find.text('Start'));
    await press(tester, find.text('Tap'));
    engine.time = 400000;
    await press(tester, find.text('Tap'));
    expect(find.text('150'), findsWidgets);
    expect(engine.commands.last, 'tempo 150');
    expect(engine.status.isPlaying, isFalse);

    await tester.pump(const Duration(seconds: 2));
    expect(engine.commands.last, 'start');
  });

  testWidgets('Start while tapping starts at once, and only once', (
    tester,
  ) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    await press(tester, find.text('Start'));
    await press(tester, find.text('Tap'));
    await press(tester, find.text('Start'));
    await tester.pump(const Duration(seconds: 3));
    expect(engine.commands, ['start', 'stop', 'start']);
  });

  testWidgets('tapping while stopped starts nothing', (tester) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    await press(tester, find.text('Tap'));
    await tester.pump(const Duration(seconds: 3));
    expect(engine.commands, isEmpty);
  });

  testWidgets('the practice tools that are on count from the next start', (
    tester,
  ) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    await press(tester, find.bySemanticsLabel('Count-in: Off'));
    expect(find.text('On'), findsOneWidget);
    await press(tester, find.text('Timer'));
    await press(tester, find.text('Speed'));
    await press(tester, find.text('Start'));
    expect(
      engine.status.practice,
      const Practice(
        hasCountIn: true,
        timerSeconds: 300,
        speedTrainer: SpeedTrainer(barsPerStep: 4, stepBpm: 2, highestBpm: 180),
      ),
    );
  });

  testWidgets('the speed trainer shows its tempo, and locks the sections', (
    tester,
  ) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(tester, engine, piece: designPiece);
    await press(tester, find.text('Speed'));
    await press(tester, find.text('Start'));
    engine
      ..time = 1000
      ..report(beatAt(1000, note: 0, bpm: 61));
    await tester.pump();
    await tester.pump();
    expect(find.text('61'), findsOneWidget);
    expect(
      find.text('43'),
      findsOneWidget,
      reason: 'the section keeps its own',
    );

    final before = [...engine.commands];
    await press(tester, find.text('Section 2'));
    await press(tester, find.bySemanticsLabel('Add section'));
    expect(engine.commands, before);
  });

  testWidgets('the volume follows the slider', (tester) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    await press(tester, find.bySemanticsLabel('Volume'));
    expect(engine.commands.single, startsWith('volume '));
  });

  testWidgets('a sound problem is shown while there is one', (tester) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    Future<void> show(String? message) async {
      engine.show(statusWith(message: message));
      await tester.pump();
      await tester.pump();
    }

    await show('No sound: no speakers or headphones were found');
    expect(find.textContaining('no speakers'), findsOneWidget);
    await show(null);
    expect(find.textContaining('no speakers'), findsNothing);
  });
}
