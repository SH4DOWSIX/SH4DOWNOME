import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/data/settings_editor.dart';
import 'package:sh4downome/data/updates.dart';

import '../../support/fake_engine.dart';
import '../../support/fake_releases.dart';
import '../../support/open_app.dart';

void main() {
  late FakeReleases releases;
  late List<Uri> opened;
  setUp(() {
    releases = FakeReleases(const Version(6, 0, 0));
    opened = [];
  });

  Future<void> open(
    WidgetTester tester, {
    bool checksAtStart = true,
    Settings settings = const Settings(),
  }) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(
      tester,
      engine,
      piece: designPiece,
      settings: settings,
      overrides: [
        releasesProvider.overrideWithValue(releases),
        pageOpenerProvider.overrideWithValue((page) async {
          opened.add(page);
          return true;
        }),
        checksForUpdatesAtStartProvider.overrideWithValue(checksAtStart),
      ],
    );
  }

  /// As long as the app waits before it checks.
  Future<void> waitForTheCheck(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pump();
    await tester.pump();
  }

  const line = 'Version 6.0.0 is available';

  testWidgets('a newer version is announced a few seconds after the start', (
    tester,
  ) async {
    await open(tester);
    expect(find.text(line), findsNothing);
    await waitForTheCheck(tester);
    expect(find.text(line), findsOneWidget);
    await press(tester, 'Open');
    expect(opened, [releases.page]);
    expect(find.text(line), findsNothing);
  });

  testWidgets('Later takes the line away', (tester) async {
    await open(tester);
    await waitForTheCheck(tester);
    await press(tester, 'Later');
    expect(find.text(line), findsNothing);
    expect(opened, isEmpty);
  });

  testWidgets('Ignore takes the line away, and keeps it away', (tester) async {
    await open(tester);
    await waitForTheCheck(tester);
    await press(tester, 'Ignore');
    expect(find.text(line), findsNothing);
    final app = ProviderScope.containerOf(
      tester.element(find.byType(MainWindow)),
    );
    expect(app.read(settingsProvider).ignoredUpdate, '6.0.0');
  });

  testWidgets('an ignored version is not announced', (tester) async {
    await open(tester, settings: const Settings(ignoredUpdate: '6.0.0'));
    await waitForTheCheck(tester);
    expect(find.text(line), findsNothing);
  });

  testWidgets('nothing is checked unless the app was started for real', (
    tester,
  ) async {
    await open(tester, checksAtStart: false);
    await waitForTheCheck(tester);
    expect(find.text(line), findsNothing);
  });

  testWidgets('Settings checks when asked, and then opens the page', (
    tester,
  ) async {
    releases.latestVersion = appVersion;
    await open(tester, checksAtStart: false);
    await press(tester, 'Settings');
    await press(tester, 'Check for updates: Version $appVersion');
    expect(
      find.bySemanticsLabel('Check for updates: Up to date, $appVersion'),
      findsOneWidget,
    );

    releases.isOffline = true;
    await press(tester, 'Check for updates: Up to date, $appVersion');
    expect(
      find.bySemanticsLabel('Check for updates: Could not check'),
      findsOneWidget,
    );

    releases
      ..isOffline = false
      ..latestVersion = const Version(6, 0, 0);
    await press(tester, 'Check for updates: Could not check');
    await press(tester, 'Check for updates: 6.0.0 available');
    expect(opened, [releases.page]);
    // Found in Settings, it is not announced as well.
    await press(tester, 'Done');
    expect(find.text(line), findsNothing);
  });

  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  Future<void> expectLook(WidgetTester tester, String name) => expectLater(
    find.byType(MainWindow),
    matchesGoldenFile('../../images/$name.png'),
  );

  testWidgets('the line looks like the line for problems', (tester) async {
    await open(tester);
    await waitForTheCheck(tester);
    await expectLook(tester, 'update_line');
  }, variant: windows);

  testWidgets('the Settings row says what was found', (tester) async {
    await open(tester);
    await waitForTheCheck(tester);
    await press(tester, 'Settings');
    final row = find.bySemanticsLabel('Check for updates: 6.0.0 available');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await expectLook(tester, 'settings_updates');
  }, variant: windows);
}
