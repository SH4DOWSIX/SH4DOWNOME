import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';

/// The Beat Window with the bar of the approved design, compared with saved images. After a wanted
/// change, look at the new images that `flutter test --update-goldens` makes.
void main() {
  FakeEngine engineAtSecondBar() => FakeEngine(
    status: statusWith(
      isPlaying: true,
      timerFromUs: 0,
      section: designPiece.section,
      practice: const Practice(
        hasCountIn: false,
        timerSeconds: 300,
        speedTrainer: SpeedTrainer(barsPerStep: 4, stepBpm: 2, highestBpm: 180),
      ),
    ),
  );

  Future<void> hearSecondBar(WidgetTester tester, FakeEngine engine) async {
    engine
      ..time = 48000000
      ..report(beatAt(48000000, note: 0, bar: 1, bpm: 43));
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump();
    }
  }

  testWidgets('it looks as designed inside the app', (tester) async {
    final engine = engineAtSecondBar();
    await openApp(tester, engine, piece: designPiece);
    await tester.tap(find.bySemanticsLabel('Beat Window'));
    await tester.pump();
    await tester.pump();
    await hearSecondBar(tester, engine);
    await expectLater(
      find.byType(MainWindow),
      matchesGoldenFile('../images/beat_window_in_app.png'),
    );
  });

  testWidgets('its own window is the same without buttons', (tester) async {
    const window = MethodChannel('sh4downome/beat_window');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(window, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(window, null));

    final engine = engineAtSecondBar();
    await openApp(
      tester,
      engine,
      app: const BeatWindow(),
      size: const Size(800, 640),
    );
    await hearSecondBar(tester, engine);
    await expectLater(
      find.byType(BeatWindow),
      matchesGoldenFile('../images/beat_window_own.png'),
    );
  });
}
