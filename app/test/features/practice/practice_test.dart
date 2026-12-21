import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/practice_settings.dart';
import 'package:sh4downome/engine/engine.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

void main() {
  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pump();
    await tester.pump();
  }

  Future<void> type(WidgetTester tester, String field, String text) async {
    await tester.tap(find.bySemanticsLabel(RegExp('^$field: .*type a value')));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  Future<FakeEngine> open(WidgetTester tester, {bool isPlaying = false}) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(tester, engine, piece: designPiece);
    if (isPlaying) await press(tester, 'Start');
    await press(tester, RegExp('^Timer: '));
    engine.commands.clear();
    return engine;
  }

  PracticeSettings settings(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MainWindow)))
          .read(practiceSettingsProvider);

  bool isEnabled(WidgetTester tester, String label) => tester
      .getSemantics(find.bySemanticsLabel(label))
      .getSemanticsData()
      .flagsCollection
      .isEnabled
      .toBoolOrNull()!;

  testWidgets('the values in the practice bar open it, with the defaults', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Timer and speed'), findsOneWidget);
    for (final label in [
      'Minutes: 5, type a value',
      'Seconds: 00, type a value',
      'Every: 4 bars, type a value',
      'Add: 2 BPM, type a value',
      'Stop at: 180 BPM, type a value',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('the speed trainer value opens it too', (tester) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    await press(tester, RegExp('^Speed trainer: '));
    expect(find.text('Timer and speed'), findsOneWidget);
  });

  testWidgets('while stopped, the next start brings the new values', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'Timer');
    await press(tester, 'More: Minutes');
    await type(tester, 'Seconds', '30');
    await press(tester, 'Speed trainer');
    await type(tester, 'Every', '1');
    await type(tester, 'Add', '5');
    await type(tester, 'Stop at', '150');
    await press(tester, 'Count-in');
    expect(engine.commands, everyElement(startsWith('practice ')));
    await press(tester, 'Done');
    expect(find.text('6:30'), findsOneWidget);
    expect(find.text('+5 / 1 bar'), findsOneWidget);

    await press(tester, 'Start');
    expect(
      engine.status.practice,
      const Practice(
        hasCountIn: true,
        timerSeconds: 390,
        speedTrainer: SpeedTrainer(barsPerStep: 1, stepBpm: 5, highestBpm: 150),
      ),
    );
  });

  testWidgets('while playing, each change is heard straight away', (
    tester,
  ) async {
    final engine = await open(tester, isPlaying: true);
    await press(tester, 'Timer');
    await press(tester, 'More: Minutes');
    await press(tester, 'Speed trainer');
    await press(tester, 'Less: Add');
    // Values of a tool that is off change nothing that is heard.
    await press(tester, 'Timer');
    await press(tester, 'More: Seconds');
    expect(engine.commands, [
      'practice 5:00',
      'practice 6:00',
      'practice 6:00, +2/4 to 180',
      'practice 6:00, +1/4 to 180',
      'practice +1/4 to 180',
    ]);
    expect(engine.status.practice.speedTrainer?.stepBpm, 1);
  });

  testWidgets('X puts everything back, Done keeps it', (tester) async {
    final engine = await open(tester, isPlaying: true);
    await press(tester, 'Timer');
    await press(tester, 'More: Minutes');
    await press(tester, 'Count-in');
    await press(tester, 'Close');
    expect(settings(tester), const PracticeSettings());
    expect(engine.commands.last, 'practice ');
    expect(engine.status.practice, const Practice(hasCountIn: false));

    await press(tester, RegExp('^Timer: '));
    await press(tester, 'Count-in');
    await press(tester, 'Done');
    expect(settings(tester).hasCountIn, isTrue);
  });

  testWidgets('the timer is never shorter than a second', (tester) async {
    await open(tester);
    await type(tester, 'Seconds', '2');
    await type(tester, 'Minutes', '0');
    expect(settings(tester).timerSeconds, 2);
    await press(tester, 'Less: Seconds');
    expect(settings(tester).timerSeconds, 1);
    expect(isEnabled(tester, 'Less: Seconds'), isFalse);
    expect(isEnabled(tester, 'Less: Minutes'), isFalse);

    await type(tester, 'Minutes', '1');
    await type(tester, 'Seconds', '0');
    expect(settings(tester).timerSeconds, 60);
    expect(isEnabled(tester, 'Less: Minutes'), isFalse);
    expect(isEnabled(tester, 'Less: Seconds'), isFalse);
  });

  testWidgets('a speed trainer switched off keeps its tempo until Stop', (
    tester,
  ) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(tester, engine, piece: designPiece);
    await press(tester, 'Speed');
    await press(tester, 'Start');
    engine
      ..time = 1000
      ..report(beatAt(1000, note: 0, bpm: 61));
    await tester.pump();
    await press(tester, 'Speed');
    expect(engine.commands.last, 'practice ');
    expect(find.text('61'), findsOneWidget);
    await tester.tap(find.text('Section 2'));
    await tester.pump();
    expect(
      engine.commands.last,
      'section Section 2',
      reason: 'the sections are no longer locked',
    );

    await press(tester, 'Stop');
    expect(find.text('43'), findsWidgets);
    expect(find.text('61'), findsNothing);
  });
}
