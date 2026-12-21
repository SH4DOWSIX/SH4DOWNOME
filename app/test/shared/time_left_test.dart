import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/time_left.dart';

import '../support/fake_engine.dart';

void main() {
  test('time is written as on a clock', () {
    expect(minutesAndSeconds(300), '5:00');
    expect(minutesAndSeconds(9), '0:09');
    expect(minutesAndSeconds(3601), '60:01');
  });

  testWidgets('the timer goes down from the first click', (tester) async {
    const second = Duration.microsecondsPerSecond;
    final engine = FakeEngine();
    final shown = <int?>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [engineProvider.overrideWithValue(engine)],
        child: TimeLeftBuilder(
          builder: (_, secondsLeft) {
            shown.add(secondsLeft);
            return const SizedBox();
          },
        ),
      ),
    );
    Future<void> showAt(int time) async {
      engine.time = time;
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }

    await showAt(0);
    expect(shown, [null]);

    engine.show(
      statusWith(
        isPlaying: true,
        timerFromUs: second,
        practice: const Practice(hasCountIn: false, timerSeconds: 60),
      ),
    );
    await showAt(second ~/ 2);
    expect(shown.last, 60, reason: 'the first click is still to be heard');
    await showAt(second * 5 ~/ 2);
    expect(shown.last, 59);
    await showAt(second * 100);
    expect(shown.last, 0);

    engine.show(statusWith());
    await showAt(second * 101);
    expect(shown.last, isNull);
  });
}
