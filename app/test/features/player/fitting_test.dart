import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

void main() {
  for (final size in const [
    // A bit less than what is left inside the smallest window on Windows.
    Size(360, 520),
    Size(941, 520),
    Size(2560, 1400),
  ]) {
    for (final textScale in [1.0, 1.5]) {
      testWidgets('everything fits in ${size.width} by ${size.height}, '
          'with text of $textScale', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = textScale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final engine = FakeEngine(
          status: statusWith(message: 'No sound: ${'no device ' * 20}'),
        );
        await openApp(tester, engine, size: size, piece: designPiece);
        expect(tester.takeException(), isNull);
        expect(find.text('Start').hitTestable(), findsOneWidget);
      });
    }
  }

  testWidgets('it works with the keyboard alone', (tester) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    for (var presses = 0; presses < 40; presses++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus!.context!;
      final hasStart = find.descendant(
        of: find.byElementPredicate((element) => element == focused),
        matching: find.text('Start'),
      );
      if (hasStart.evaluate().isNotEmpty) break;
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(engine.commands, ['start']);
  });

  testWidgets('closing the app ends the sound first', (tester) async {
    final engine = FakeEngine();
    await openApp(tester, engine);
    await tester.binding.handleRequestAppExit();
    expect(engine.commands, ['close']);
  });
}
