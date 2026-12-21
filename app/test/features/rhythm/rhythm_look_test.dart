import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/engine/engine.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';
import '../../support/real_engine.dart';

/// Rhythm, compared with saved images. After a wanted change, look at the new images that
/// `flutter test --update-goldens` makes.
void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.tap(find.bySemanticsLabel(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, Size size) async {
    final engine = FakeEngine(
      status: statusWith(section: designPiece.section),
      music: music,
    );
    await openApp(tester, engine, size: size, piece: designPiece);
    await press(tester, RegExp('^Time: '));
  }

  Future<void> expectLook(String name) => expectLater(
    find.byType(MainWindow),
    matchesGoldenFile('../../images/$name.png'),
  );

  testWidgets('Time looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await expectLook('rhythm_time');
  });

  testWidgets('in a wide window, it is where the sections were', (
    tester,
  ) async {
    await open(tester, wideWindow);
    await press(tester, '6/8');
    await expectLook('rhythm_wide');
  });

  for (final textScale in [1.0, 1.5]) {
    testWidgets('everything fits a low window, with text of $textScale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await open(tester, const Size(360, 520));
      expect(tester.takeException(), isNull);
    });
  }
}
