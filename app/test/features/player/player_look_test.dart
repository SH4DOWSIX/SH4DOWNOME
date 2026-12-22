import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

/// The main screen with the piece of the approved designs, compared with saved images. After a
/// wanted change, look at the new images that `flutter test --update-goldens` makes.
void main() {
  for (final (name, size) in [('narrow', narrowWindow), ('wide', wideWindow)]) {
    testWidgets('the $name main screen looks as designed', (tester) async {
      final engine = FakeEngine(
        status: statusWith(section: designPiece.section),
      );
      await openApp(tester, engine, size: size, piece: designPiece);
      await expectLater(
        find.byType(MainWindow),
        matchesGoldenFile('../../images/player_$name.png'),
      );
    });
  }

  testWidgets('a phone on its side has the wide main screen', (tester) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(
      tester,
      engine,
      size: phoneOnItsSide,
      piece: designPiece,
      hasOwnWindows: false,
    );
    await expectLater(
      find.byType(MainWindow),
      matchesGoldenFile('../../images/player_phone_on_its_side.png'),
    );
  });
}
