import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/data/piece_file.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/engine/engine.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

/// Settings, compared with saved images. After a wanted change, look at the new images that
/// `flutter test --update-goldens` makes.
void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  Future<void> open(
    WidgetTester tester,
    Size size, {
    Settings settings = const Settings(),
    FakePieceFiles? pieceFiles,
  }) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(
      tester,
      engine,
      size: size,
      library: designLibrary,
      settings: settings,
      pieceFiles: pieceFiles,
    );
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, Pattern label) async {
    final found = find.bySemanticsLabel(label);
    await tester.ensureVisible(found);
    await tester.tap(found);
    await tester.pumpAndSettle();
  }

  Future<void> expectLook(String name) => expectLater(
    find.byType(MainWindow),
    matchesGoldenFile('../../images/$name.png'),
  );

  testWidgets('it looks as designed', (tester) async {
    await open(
      tester,
      narrowWindow,
      settings: const Settings(volumePercent: 90),
    );
    await expectLook('settings_narrow');
  }, variant: windows);

  testWidgets('in a wide window, it is where the sections were', (
    tester,
  ) async {
    await open(
      tester,
      wideWindow,
      settings: const Settings(
        visualSyncMs: 500,
        accent: Color(0xFF1D9A8A),
        wording: Wording.songs,
      ),
    );
    await expectLook('settings_wide');
  }, variant: windows);

  testWidgets('the click sounds look as drawn', (tester) async {
    await open(
      tester,
      narrowWindow,
      settings: const Settings(sound: SoundSet.wooden3),
    );
    await press(tester, 'Click sound: Wooden 3');
    await expectLook('settings_sound');
  });

  testWidgets('a colour of one\'s own looks as drawn', (tester) async {
    await open(
      tester,
      narrowWindow,
      settings: const Settings(accent: Color(0xFF1D9A8A)),
    );
    await press(tester, 'Accent: custom colour');
    await expectLook('settings_accent');
  });

  testWidgets('what to call them looks as drawn', (tester) async {
    await open(tester, narrowWindow);
    await press(tester, 'Call them: Pieces');
    await expectLook('settings_wording');
  });

  testWidgets('Export looks as designed', (tester) async {
    await open(tester, narrowWindow);
    await press(tester, 'Export pieces');
    await press(tester, 'Select none');
    for (final name in ['16th 4/4', 'A Time of Wonder', 'Andantino']) {
      await press(tester, name);
    }
    await expectLook('settings_export');
  }, variant: windows);

  testWidgets('Import looks as drawn', (tester) async {
    final files = FakePieceFiles()
      ..toOpen = writeExportFile([
        for (final name in [
          'Nocturne',
          'Andantino',
          'A Time of Wonder',
          '16th 4/4',
        ])
          Piece(name: name, sections: [sectionWith()]),
      ], const []);
    await open(tester, narrowWindow, pieceFiles: files);
    await press(tester, 'Import pieces');
    await press(tester, 'A Time of Wonder, Replaces yours');
    await expectLook('settings_import');
  }, variant: windows);

  testWidgets('the keyboard shortcuts look like the other lists', (
    tester,
  ) async {
    await open(tester, narrowWindow);
    await press(tester, 'Shortcuts');
    await expectLook('settings_shortcuts');
  }, variant: windows);
}
