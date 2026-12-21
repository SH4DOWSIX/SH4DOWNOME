import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/playhead.dart';
import 'package:sh4downome/shared/playhead_builder.dart';

import '../support/fake_engine.dart';

void main() {
  Playhead? shown;

  Future<FakeEngine> open(WidgetTester tester, {bool isPlaying = true}) async {
    final engine = FakeEngine(status: statusWith(isPlaying: isPlaying));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [engineProvider.overrideWithValue(engine)],
        child: PlayheadBuilder(
          builder: (_, playhead) {
            shown = playhead;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pump();
    return engine;
  }

  Future<void> pumpAt(WidgetTester tester, FakeEngine engine, int time) async {
    engine.time = time;
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a beat shows when it is heard, not when it is reported', (
    tester,
  ) async {
    final engine = await open(tester);
    engine
      ..report(beatAt(1000, note: 0))
      ..report(beatAt(2000, note: 1));
    await pumpAt(tester, engine, 999);
    expect(shown, isNull);
    await pumpAt(tester, engine, 1000);
    expect(shown?.note, 0);
    await pumpAt(tester, engine, 2000);
    expect(shown?.note, 1);
    engine.stop();
    await pumpAt(tester, engine, 2001);
    expect(shown, isNull);
  });

  testWidgets('with visual sync, a beat shows that much later', (tester) async {
    final engine = await open(tester);
    engine
      ..changeLook(accentRgb: 0xD0252B, visualSyncMs: 240)
      ..report(beatAt(1000, note: 0));
    await pumpAt(tester, engine, 240999);
    expect(shown, isNull);
    await pumpAt(tester, engine, 241000);
    expect(shown?.note, 0);
  });

  testWidgets('another section shows when it is heard, not when it is chosen', (
    tester,
  ) async {
    final engine = await open(tester);
    engine
      ..report(beatAt(1000, note: 0))
      ..changeSection(sectionWith(label: 'Coda', beats: 3))
      ..report(beatAt(2000, note: 1))
      ..report(beatAt(3000, note: 0, barId: 2));
    await pumpAt(tester, engine, 2000);
    expect((shown?.section.label, shown?.bar.length), ('Section 1', 4));
    await pumpAt(tester, engine, 3000);
    expect((shown?.section.label, shown?.bar.length), ('Coda', 3));
  });

  testWidgets('a change of accents shows without another bar', (tester) async {
    final engine = await open(tester);
    engine.report(beatAt(1000, note: 0));
    await pumpAt(tester, engine, 1000);
    engine.changeAccents([false, true, false, false]);
    await tester.pump();
    await pumpAt(tester, engine, 1001);
    expect(shown?.section.accents, [false, true, false, false]);
  });

  testWidgets('no frames are drawn while stopped', (tester) async {
    await open(tester, isPlaying: false);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
