import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

/// Add section range, compared with saved images. After a wanted change, look at the new images
/// that `flutter test --update-goldens` makes.
void main() {
  Future<void> open(WidgetTester tester, Size size) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(tester, engine, size: size, piece: designPiece);
    await tester.tap(find.bySemanticsLabel('Add section range'));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String field, String text) async {
    await tester.tap(find.bySemanticsLabel(RegExp('^$field: .*type a value')));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> expectLook(String name) => expectLater(
    find.byType(MainWindow),
    matchesGoldenFile('../../images/$name.png'),
  );

  testWidgets('it looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await expectLook('section_range_narrow');
  });

  testWidgets('in a wide window, it is where the sections were', (
    tester,
  ) async {
    await open(tester, wideWindow);
    await expectLook('section_range_wide');
  });

  testWidgets('a long range going down keeps its numbers apart', (
    tester,
  ) async {
    await open(tester, narrowWindow);
    await type(tester, 'From', '160');
    await type(tester, 'Down to', '40');
    await type(tester, 'In steps of', '1');
    await expectLook('section_range_long');
  });
}
