import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';
import '../../support/real_engine.dart';

/// The pattern in the approved design.
final designPattern = [
  written(NoteValue.eighth, stroke: Stroke.accent),
  written(NoteValue.sixteenth),
  written(NoteValue.sixteenth),
  written(NoteValue.eighth, isDotted: true),
  written(NoteValue.sixteenth),
  ...equalNotes(3, NoteValue.eighth, tuplet: 3),
  written(NoteValue.quarter, stroke: Stroke.rest),
];

/// The pattern editor, compared with saved images. After a wanted change, look at the new images
/// that `flutter test --update-goldens` makes.
void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.ensureVisible(find.bySemanticsLabel(label).last);
    await tester.tap(find.bySemanticsLabel(label).last);
    await tester.pumpAndSettle();
  }

  /// Opens the editor on a saved pattern that the chosen section plays.
  Future<void> edit(WidgetTester tester, Size size, List<Note> notes) async {
    final section = designPiece.section.copyWith(notes: notes, isCustom: true);
    await openApp(
      tester,
      FakeEngine(
        status: statusWith(section: section),
        music: music,
      ),
      size: size,
      library: Library(
        pieces: [
          Piece(name: 'Piece', sections: [section]),
        ],
        patterns: [SavedPattern(name: 'Custom Pattern', notes: notes)],
      ),
    );
    await press(tester, RegExp('^Time: '));
    await press(tester, 'Subdivision');
    await press(tester, 'Edit');
  }

  Future<void> expectLook(String name) => expectLater(
    find.byType(MainWindow),
    matchesGoldenFile('../../images/$name.png'),
  );

  testWidgets('it looks as designed', (tester) async {
    await edit(tester, narrowWindow, designPattern);
    await expectLook('pattern_editor_narrow');
  });

  testWidgets('a selected note is marked, and can be changed', (tester) async {
    await edit(tester, narrowWindow, designPattern);
    await press(tester, RegExp('^Note 4: '));
    await expectLook('pattern_editor_selected');
  });

  testWidgets('a new pattern starts empty', (tester) async {
    await openApp(
      tester,
      FakeEngine(
        status: statusWith(section: designPiece.section),
        music: music,
      ),
      library: Library(pieces: [designPiece]),
    );
    await press(tester, RegExp('^Time: '));
    await press(tester, 'Subdivision');
    await press(tester, 'New pattern');
    await expectLook('pattern_editor_new');
  });

  testWidgets('a long pattern goes on in more lines, with barlines', (
    tester,
  ) async {
    await edit(tester, narrowWindow, [
      ...designPattern,
      written(NoteValue.half),
      ...equalNotes(4, NoteValue.thirtySecond),
      ...equalNotes(5, NoteValue.sixteenth, tuplet: 5),
      written(NoteValue.sixtyFourth),
      written(NoteValue.sixtyFourth, stroke: Stroke.rest),
      written(NoteValue.sixteenth, isDotted: true),
      written(NoteValue.eighth, stroke: Stroke.accent),
      written(NoteValue.whole),
    ]);
    await expectLook('pattern_editor_long');
  });

  testWidgets('in a wide window, it is where the sections were', (
    tester,
  ) async {
    await edit(tester, wideWindow, designPattern);
    await expectLook('pattern_editor_wide');
  });
}
