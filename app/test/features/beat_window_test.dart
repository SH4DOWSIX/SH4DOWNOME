import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/fake_engine.dart';

void main() {
  Future<void> open(WidgetTester tester, FakeEngine engine, Widget app) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [engineProvider.overrideWithValue(engine)],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('the main window opens, pins and closes it', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine, const MainWindow());
    await press(tester, 'Open Beat Window');
    await press(tester, 'On top: off');
    await press(tester, 'Close Beat Window');
    await press(tester, 'On top: on');
    expect(engine.commands, [
      'open beat window',
      'on top true',
      'close beat window',
      'on top false',
    ]);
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
    tester.view
      ..physicalSize = const Size(160, 200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, FakeEngine(), const BeatWindow());
    expect(tester.takeException(), isNull);
  });
}
