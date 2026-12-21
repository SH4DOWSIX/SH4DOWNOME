import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/beat_row.dart';
import 'package:sh4downome/shared/theme.dart';

import '../support/fake_engine.dart';

void main() {
  Future<void> open(WidgetTester tester, FakeEngine engine) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [engineProvider.overrideWithValue(engine)],
        child: const MainWindow(),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
    await tester.pump();
  }

  List<int> litBlocks(WidgetTester tester) {
    final colors = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(BeatRow),
            matching: find.byType(Container),
          ),
        )
        .map((block) => block.color)
        .toList();
    return [
      for (final (place, color) in colors.indexed)
        if (color == AppColors.accent) place,
    ];
  }

  testWidgets('the button starts and stops', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    await press(tester, 'Start');
    await press(tester, 'Stop');
    expect(engine.commands, ['start', 'stop']);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('the tempo changes in steps, and stays possible', (tester) async {
    final engine = FakeEngine(
      status: statusWith(section: sectionWith(bpm: 295)),
    );
    await open(tester, engine);
    await press(tester, '+10');
    expect(find.text('300'), findsOneWidget);
    await press(tester, '−1');
    await press(tester, '−10');
    expect(engine.commands, ['tempo 300', 'tempo 299', 'tempo 289']);

    engine.changeTempo(5);
    await tester.pump();
    await tester.pump();
    await press(tester, '−10');
    expect(engine.commands.last, 'tempo 1');
  });

  testWidgets('a beat lights up when it is heard, not when it is reported', (
    tester,
  ) async {
    final engine = FakeEngine(status: statusWith(isPlaying: true));
    await open(tester, engine);
    engine
      ..report(beatAt(1000, note: 0))
      ..report(beatAt(2000, note: 1));
    await tester.pump();
    expect(litBlocks(tester), isEmpty);

    engine.time = 1000;
    await tester.pump();
    await tester.pump();
    expect(litBlocks(tester), [0]);

    engine.time = 2000;
    await tester.pump();
    await tester.pump();
    expect(litBlocks(tester), [1]);

    await press(tester, 'Stop');
    expect(litBlocks(tester), isEmpty);
  });

  testWidgets('no frames are drawn while stopped', (tester) async {
    await open(tester, FakeEngine());
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a sound problem is shown', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    engine.show(
      statusWith(message: 'No sound: no speakers or headphones were found'),
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('no speakers'), findsOneWidget);
  });

  testWidgets('it works with the keyboard alone', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    for (var button = 0; button < 7; button++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(engine.commands, ['start']);
  });

  testWidgets('everything fits in a small window with large text', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 420)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, FakeEngine());
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing the app ends the sound first', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    await tester.binding.handleRequestAppExit();
    expect(engine.commands, ['close']);
  });
}
