import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/features/practice/practice_screen.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

/// Timer and speed, compared with saved images. After a wanted change, look at the new images
/// that `flutter test --update-goldens` makes.
void main() {
  /// As in the design: the timer and the speed trainer on, the count-in off.
  Future<void> open(WidgetTester tester, Size size) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(tester, engine, size: size, piece: designPiece);
    await tester.tap(find.bySemanticsLabel(RegExp('^Timer: ')));
    await tester.pumpAndSettle();
    for (final tool in ['Timer', 'Speed trainer']) {
      await tester.tap(
        find.descendant(
          of: find.byType(PracticeScreen),
          matching: find.bySemanticsLabel(tool),
        ),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> expectLook(String name) => expectLater(
    find.byType(MainWindow),
    matchesGoldenFile('../../images/$name.png'),
  );

  testWidgets('it looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await expectLook('practice_narrow');
  });

  testWidgets('in a wide window, it is where the sections were', (
    tester,
  ) async {
    await open(tester, wideWindow);
    await expectLook('practice_wide');
  });
}
