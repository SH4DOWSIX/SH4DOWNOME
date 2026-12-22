import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/app_folder.dart';
import 'package:sh4downome/data/library_editor.dart';
import 'package:sh4downome/data/piece_file.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/data/settings_editor.dart';
import 'package:sh4downome/data/settings_file.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/engine/rust_engine.dart';
import 'package:sh4downome/features/player/section_row.dart';
import 'package:sh4downome/main.dart';

/// The whole app, with the real engine, its own files and the window or screen it runs in. Run by
/// `cargo xtask whole-app` on Windows, and `cargo xtask whole-app emulator` on an Android emulator.
///
/// The pieces and settings are in a folder of the test's own, never in those of the user.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late AppFolder folder;
  setUpAll(() {
    // The Windows program keeps its window places in APPDATA when it closes.
    final appData = Platform.environment['APPDATA'] ?? '';
    if (Platform.isWindows && !appData.endsWith(_windowsFolder)) {
      fail('Run with `cargo xtask whole-app`, which keeps your own folder out');
    }
  });
  setUp(() async {
    folder = AppFolder(
      await Directory.systemTemp.createTemp('sh4downome whole app '),
    );
    // Silent, as the other tests with the real engine are.
    await folder.write(
      'settings.json',
      writeSettingsFile(const Settings(volumePercent: 0)),
    );
  });
  tearDown(() => folder.directory.delete(recursive: true));

  testWidgets('a piece is built, played, changed while playing, and kept', (
    tester,
  ) async {
    var engine = await _open(tester, folder);

    await _press(tester, find.bySemanticsLabel('New piece'));
    await _type(tester, 'Whole app');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _settle(tester);
    expect(find.text('Whole app'), findsWidgets);

    await _press(tester, find.bySemanticsLabel('Add section'));
    await _typeTempo(tester, 97);
    await _press(tester, find.bySemanticsLabel(RegExp('^Time: ')));
    await _press(tester, find.bySemanticsLabel('3/4'));
    await _press(tester, find.bySemanticsLabel('Subdivision'));
    await _press(tester, find.bySemanticsLabel('Eighth triplets'));
    await _press(tester, find.text('Done'));
    expect(_chosen(tester).label, 'Section 2');

    final beats = <Beat>[];
    final listening = engine.watchBeats().listen(beats.add);
    await _press(tester, find.text('Start'));
    await _waitFor(tester, () => beats.length >= 6);
    expect(find.textContaining(RegExp(r'^Bar \d of 3$')), findsOneWidget);
    expect(beats.first.bpm, 97);
    expect(beats.first.isCountIn, isFalse);
    expect(beats.take(3).map((beat) => beat.note), [0, 1, 2]);

    final beforeChanges = beats.length;
    await _typeTempo(tester, 130);
    await _waitFor(tester, () => beats.last.bpm == 130);
    await _press(tester, find.text('Section 1'));
    await _waitFor(tester, () => beats.last.bpm == 120);
    await _press(tester, find.text('Section 2'));
    await _waitFor(tester, () => beats.last.bpm == 130);
    final changed = beats.sublist(beforeChanges - 1);
    for (final (index, beat) in changed.indexed.skip(1)) {
      final before = changed[index - 1];
      expect(beat.heardAtUs, greaterThan(before.heardAtUs));
      expect(beat.bar, greaterThanOrEqualTo(before.bar), reason: 'no restart');
    }
    expect(beats.where((beat) => beat.isCountIn), isEmpty);

    await _press(tester, find.textContaining(RegExp('^Bar ')));
    expect(find.text('Start'), findsOneWidget);
    await listening.cancel();

    final library = writePieceFile(_app(tester).read(libraryProvider));
    final settings = _app(tester).read(settingsProvider);
    await _close(tester);

    engine = await _open(tester, folder);
    expect(writePieceFile(_app(tester).read(libraryProvider)), library);
    expect(_app(tester).read(settingsProvider), settings);
    expect(find.text('Whole app'), findsWidgets);
    final chosen = _chosen(tester);
    expect(chosen.label, 'Section 2');
    expect(chosen.bpm, 130);
    expect((chosen.timeTop, chosen.timeBottom), (3, 4));
    expect(chosen.notes, hasLength(3), reason: 'eighth triplets');
    expect(find.bySemanticsLabel('Tempo: 130, type a value'), findsOneWidget);

    final heard = engine.watchBeats().take(3).toList().timeout(_longestWait);
    await _press(tester, find.text('Start'));
    expect((await heard).map((beat) => (beat.bpm, beat.note)), [
      (130, 0),
      (130, 1),
      (130, 2),
    ]);
    await _close(tester);
  });
}

/// Opens the app as `main` does, with the pieces and settings in this folder.
Future<RustEngine> _open(WidgetTester tester, AppFolder folder) async {
  final engine = await RustEngine.load();
  await tester.pumpWidget(await loadMainWindow(engine, folder));
  await _settle(tester);
  return engine;
}

/// Closes the app as the window's X does: everything is saved, and the engine lets go of the
/// sound card.
Future<void> _close(WidgetTester tester) async {
  expect(await tester.binding.handleRequestAppExit(), AppExitResponse.exit);
  await tester.pumpWidget(const SizedBox());
}

/// What the app holds, to compare before closing and after opening again.
ProviderContainer _app(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MainWindow)));

Section _chosen(WidgetTester tester) => tester
    .widgetList<SectionRow>(find.byType(SectionRow))
    .singleWhere((row) => row.isSelected)
    .section;

Future<void> _press(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what.last);
  await tester.tap(what.last);
  await _settle(tester);
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText).last, text);
  await _settle(tester);
}

Future<void> _typeTempo(WidgetTester tester, int bpm) async {
  await _press(
    tester,
    find.bySemanticsLabel(RegExp(r'^Tempo: \d+, type a value$')),
  );
  await _type(tester, '$bpm');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await _settle(tester);
}

/// Until the screen rests, in real time, as when a sheet has closed. While playing, the dial never
/// rests, so then for a moment only.
Future<void> _settle(WidgetTester tester) async {
  final giveUp = DateTime.now().add(_longestSettle);
  do {
    await tester.pump(_frame);
  } while (tester.binding.hasScheduledFrame && DateTime.now().isBefore(giveUp));
}

/// Fails if the engine has not done it in time.
Future<void> _waitFor(WidgetTester tester, bool Function() isDone) async {
  final giveUp = DateTime.now().add(_longestWait);
  while (!isDone()) {
    if (DateTime.now().isAfter(giveUp)) fail('Waited $_longestWait');
    await tester.pump(_frame);
  }
}

/// Where `cargo xtask whole-app` points APPDATA.
const _windowsFolder = 'sh4downome whole app';

const _frame = Duration(milliseconds: 20);

/// Longer than any of the app's animations.
const _longestSettle = Duration(seconds: 1);

/// Far longer than a few beats at 97 BPM, which take about two seconds.
const _longestWait = Duration(seconds: 15);
