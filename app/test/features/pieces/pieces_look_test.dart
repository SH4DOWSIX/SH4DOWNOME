import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

/// Pieces and its dialogs, compared with saved images. After a wanted change, look at the new
/// images that `flutter test --update-goldens` makes.
void main() {
  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.tap(find.bySemanticsLabel(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, Size size) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(tester, engine, size: size, library: designLibrary);
    await press(tester, RegExp('^Piece: '));
  }

  Future<void> expectLook(String name) => expectLater(
    find.byType(MainWindow),
    matchesGoldenFile('../../images/$name.png'),
  );

  testWidgets('the list looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await expectLook('pieces_narrow');
  });

  testWidgets('in a wide window, it is where the sections were', (
    tester,
  ) async {
    await open(tester, wideWindow);
    await press(tester, 'Rename or delete A Time of Wonder');
    await expectLook('pieces_wide');
  });

  testWidgets('a taken name looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await press(tester, 'New piece');
    await tester.enterText(find.byType(EditableText).last, 'Andantino');
    await tester.pump();
    await press(tester, 'Create');
    await expectLook('piece_name_taken');
  });

  testWidgets('the question before deleting looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await press(tester, 'Rename or delete Andantino');
    await press(tester, 'Delete');
    await expectLook('piece_delete');
  });

  for (final textScale in [1.0, 1.5]) {
    testWidgets('everything fits a low window, with text of $textScale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await open(tester, const Size(360, 520));
      await press(tester, 'New piece');
      await tester.enterText(find.byType(EditableText).last, 'Andantino');
      await tester.pump();
      await press(tester, 'Create');
      expect(tester.takeException(), isNull);
      expect(find.text('Create').hitTestable(), findsOneWidget);
    });
  }
}
