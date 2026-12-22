import 'package:flutter_test/flutter_test.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';

void main() {
  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('it is told what plays, from start to stop', (tester) async {
    final background = FakeBackgroundPlay();
    await openApp(
      tester,
      FakeEngine(),
      piece: designPiece,
      background: background,
    );
    expect(background.told, isEmpty, reason: 'nothing plays yet');

    await tap(tester, 'Start');
    await tap(tester, 'Section 2');
    await tap(tester, 'Stop');
    expect(background.told, [
      'play 16th 4/4, Section 1',
      'play 16th 4/4, Section 2',
      'end',
    ]);
  });

  testWidgets('a stop by the engine ends it too, as when the timer ends', (
    tester,
  ) async {
    final background = FakeBackgroundPlay();
    final engine = FakeEngine();
    await openApp(tester, engine, piece: designPiece, background: background);
    await tap(tester, 'Start');
    engine.show(statusWith());
    await tester.pump();
    expect(background.told, ['play 16th 4/4, Section 1', 'end']);
  });

  testWidgets('while stopped, choosing a section tells it nothing', (
    tester,
  ) async {
    final background = FakeBackgroundPlay();
    await openApp(
      tester,
      FakeEngine(),
      piece: designPiece,
      background: background,
    );
    await tap(tester, 'Section 2');
    expect(background.told, isEmpty);
  });
}
