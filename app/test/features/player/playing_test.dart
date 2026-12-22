import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/dial/dial.dart';
import 'package:sh4downome/shared/theme.dart';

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

  group('the Start button', () {
    Future<FakeEngine> playing(
      WidgetTester tester, {
      SpeedTrainer? speedTrainer,
    }) async {
      final engine = FakeEngine(
        status: statusWith(
          isPlaying: true,
          practice: Practice(hasCountIn: true, speedTrainer: speedTrainer),
        ),
      );
      await openApp(tester, engine);
      return engine;
    }

    Future<void> hear(WidgetTester tester, FakeEngine engine, Beat beat) async {
      engine
        ..time = beat.heardAtUs
        ..report(beat);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('counts the count-in, then the bars in the time signature', (
      tester,
    ) async {
      final engine = await playing(tester);
      expect(find.text('Stop'), findsOneWidget);
      expect(
        find.textContaining('of 4'),
        findsNothing,
        reason: 'nothing heard',
      );
      for (final beat in [0, 1, 2, 3]) {
        await hear(tester, engine, beatAt(beat, note: beat, isCountIn: true));
        expect(find.text('Count ${beat + 1} of 4'), findsOneWidget);
      }
      for (final (rhythmBar, shown) in [
        (0, 1),
        (1, 2),
        (3, 4),
        (4, 1),
        (9, 2),
      ]) {
        await hear(
          tester,
          engine,
          beatAt(10 + rhythmBar, note: 0, rhythmBar: rhythmBar),
        );
        expect(find.text('Bar $shown of 4'), findsOneWidget);
        expect(find.text('Stop'), findsOneWidget);
      }
    });

    testWidgets('shows the first beat, also when it comes before the start', (
      tester,
    ) async {
      // Beats and the status come by different ways, and the first beat is reported at once.
      final engine = FakeEngine();
      await openApp(tester, engine);
      engine
        ..time = 500
        ..report(beatAt(1000, note: 0));
      await tester.pump();
      engine.start(const Practice(hasCountIn: false));
      await tester.pump();
      await tester.pump();
      engine.time = 1000;
      await tester.pump();
      await tester.pump();
      expect(find.text('Bar 1 of 4'), findsOneWidget);
      expect(dial(tester).beat, 0);
    });

    testWidgets('counts the bars to each step of the speed trainer', (
      tester,
    ) async {
      final engine = await playing(
        tester,
        speedTrainer: const SpeedTrainer(
          barsPerStep: 3,
          stepBpm: 2,
          highestBpm: 180,
        ),
      );
      await hear(tester, engine, beatAt(1, note: 0, bar: 1, rhythmBar: 7));
      expect(find.text('Bar 2 of 3'), findsOneWidget);
    });

    testWidgets('is darker during the count-in', (tester) async {
      Color colour() => tester
          .widget<ColoredBox>(
            find
                .ancestor(
                  of: find.text('Stop'),
                  matching: find.byType(ColoredBox),
                )
                .first,
          )
          .color;
      final engine = await playing(tester);
      await hear(tester, engine, beatAt(0, note: 0, isCountIn: true));
      expect(colour(), const Color(0xFFB81D22));
      await hear(tester, engine, beatAt(1, note: 0));
      expect(colour(), AppColors.light);
    });
  });
}
