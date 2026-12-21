import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart';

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
    final library = Library(
      pieces: [designPiece],
      patterns: [
        SavedPattern(
          name: 'My pattern',
          notes: [
            written(NoteValue.eighth),
            written(NoteValue.sixteenth),
            written(NoteValue.sixteenth),
            written(NoteValue.eighth),
          ],
        ),
        SavedPattern(
          name: 'Left hand',
          notes: [
            written(NoteValue.eighth, isDotted: true),
            written(NoteValue.sixteenth),
            ...equalNotes(2, NoteValue.eighth),
          ],
        ),
      ],
    );
    await openApp(tester, engine, size: size, library: library);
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

  testWidgets('Subdivision looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await press(tester, 'Subdivision');
    await expectLook('rhythm_subdivision');
  });

  testWidgets('other groups of patterns look as designed', (tester) async {
    await open(tester, narrowWindow);
    await press(tester, 'Subdivision');
    await press(tester, 'Composite');
    await press(tester, '32nd, dotted 8th, 32nd');
    await press(tester, 'Silence note 3');
    await expectLook('rhythm_composite');
    await press(tester, 'Custom');
    await press(tester, 'My pattern');
    await expectLook('rhythm_custom');
  });

  testWidgets('in 6/8 there are other patterns', (tester) async {
    await open(tester, narrowWindow);
    await press(tester, '6/8');
    await press(tester, 'Subdivision');
    await press(tester, 'Tuplets');
    await press(tester, 'Quadruplets');
    await expectLook('rhythm_compound');
  });

  testWidgets('Polyrhythm looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await press(tester, 'Polyrhythm');
    await press(tester, 'Polyrhythm');
    await expectLook('rhythm_polyrhythm');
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
      await press(tester, 'Subdivision');
      expect(tester.takeException(), isNull);
      await press(tester, 'Polyrhythm');
      expect(tester.takeException(), isNull);
    });
  }
}
