import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/beat_window/beat_window_screen.dart';
import 'package:sh4downome/shared/theme.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';

void main() {
  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, FakeEngine engine, Widget app) async {
    await openApp(tester, engine, app: app);
    await tester.pumpAndSettle();
  }

  testWidgets('it opens inside the app, and closes again', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine, const MainWindow());
    await press(tester, 'Beat Window');
    expect(find.text('Style: Dial'), findsOneWidget);
    expect(find.text('Sections'), findsNothing);
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await press(tester, 'Close Beat Window');
    expect(find.text('Sections'), findsOneWidget);
    expect(engine.commands, ['start', 'stop'], reason: 'no window of its own');

    await press(tester, 'Beat Window');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Sections'), findsOneWidget);
  });

  testWidgets('it can open when playback starts, and close when it stops', (
    tester,
  ) async {
    Future<void> tap(String text) async {
      await tester.tap(find.text(text).last);
      await tester.pump();
      await tester.pump();
    }

    await openApp(
      tester,
      FakeEngine(),
      settings: const Settings(opensBeatWindow: true),
    );
    final beatWindow = find.byType(BeatWindowScreen);
    await tap('Start');
    expect(beatWindow, findsOneWidget);
    await tap('Stop');
    expect(beatWindow, findsNothing);

    // Closed by hand, it stays closed until the next start.
    await tap('Start');
    await tester.tap(find.bySemanticsLabel('Close Beat Window'));
    await tester.pump();
    expect(beatWindow, findsNothing);
    await tap('Stop');
    expect(beatWindow, findsNothing);
    await tap('Start');
    expect(beatWindow, findsOneWidget);
  });

  testWidgets('without the setting, playback does not open it', (tester) async {
    await openApp(tester, FakeEngine());
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(BeatWindowScreen), findsNothing);
  });

  testWidgets('its own window has the accent colour of the main one', (
    tester,
  ) async {
    final engine = FakeEngine();
    await open(tester, engine, const BeatWindow());
    final screen = find.byType(BeatWindowScreen);
    expect(Accent.of(tester.element(screen)), AppColors.accent);
    engine.changeLook(accentRgb: 0x2F6FDB, visualSyncMs: 0);
    await tester.pump();
    await tester.pump();
    expect(Accent.of(tester.element(screen)), const Color(0xFF2F6FDB));
  });

  testWidgets('the settings open, pin and close its own window', (
    tester,
  ) async {
    final engine = FakeEngine();
    await open(tester, engine, const MainWindow());
    await press(tester, 'Settings');
    await press(tester, 'Open in its own window');
    await press(tester, 'Always on top');
    await press(tester, 'Open in its own window');
    await press(tester, 'Always on top');
    await press(tester, 'Done');
    expect(find.text('Sections'), findsOneWidget);
    expect(engine.commands, [
      'open beat window',
      'on top true',
      'close beat window',
      'on top false',
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Android has no window of its own', (tester) async {
    await open(tester, FakeEngine(), const MainWindow());
    await press(tester, 'Settings');
    expect(find.text('Open in its own window'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('its own window has no buttons', (tester) async {
    await open(tester, FakeEngine(), const BeatWindow());
    expect(find.text('Section 1'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
    expect(find.text('Style: Dial'), findsNothing);
  });

  testWidgets('it shows how far the speed trainer and the timer are', (
    tester,
  ) async {
    final engine = FakeEngine(
      status: statusWith(
        isPlaying: true,
        timerFromUs: 0,
        practice: const Practice(
          hasCountIn: true,
          timerSeconds: 300,
          speedTrainer: SpeedTrainer(
            barsPerStep: 4,
            stepBpm: 2,
            highestBpm: 180,
          ),
        ),
      ),
    );
    await openApp(tester, engine, app: const BeatWindow());
    Future<void> hear(Beat beat) async {
      engine
        ..time = beat.heardAtUs
        ..report(beat);
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }

    await hear(beatAt(1000, note: 0, isCountIn: true));
    expect(find.textContaining('Bar '), findsNothing);
    await hear(beatAt(48000000, note: 0, bar: 1));
    expect(find.text('Bar 2 of 4'), findsOneWidget);
    expect(find.text('4:12 left'), findsOneWidget);
  });

  testWidgets('it follows a tempo change made in the main window', (
    tester,
  ) async {
    final engine = FakeEngine(
      status: statusWith(section: sectionWith(bpm: 90)),
    );
    await open(tester, engine, const BeatWindow());
    expect(find.text('90'), findsOneWidget);
    engine.changeTempo(200);
    await tester.pumpAndSettle();
    expect(find.text('200'), findsOneWidget);
  });

  testWidgets('it stays on top or closes when the main window says so', (
    tester,
  ) async {
    const window = MethodChannel('sh4downome/beat_window');
    final asked = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(window, (call) async {
      asked.add(call.arguments ?? call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(window, null));

    final engine = FakeEngine();
    await open(tester, engine, const BeatWindow());
    engine.keepBeatWindowOnTop(true);
    await tester.pumpAndSettle();
    engine.changeTempo(200);
    await tester.pumpAndSettle();
    expect(asked, [false, true], reason: 'only told when it changes');

    await engine.endStatus();
    await tester.pumpAndSettle();
    expect(asked.last, 'close');
  });

  testWidgets('it stays empty until the main window has said something', (
    tester,
  ) async {
    await open(
      tester,
      FakeEngine(status: statusWith(section: null)),
      const BeatWindow(),
    );
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('it fits in a very small window', (tester) async {
    await openApp(
      tester,
      FakeEngine(),
      app: const BeatWindow(),
      size: const Size(160, 200),
    );
    expect(tester.takeException(), isNull);
  });
}
