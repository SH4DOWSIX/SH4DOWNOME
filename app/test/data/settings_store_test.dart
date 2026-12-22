import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/app_folder.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/data/settings_file.dart';
import 'package:sh4downome/data/settings_store.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/theme.dart';

const _changed = Settings(
  sound: SoundSet.wooden3,
  volumePercent: 15,
  visualSyncMs: 240,
  accent: Color(0xFF1D9A8A),
  wording: Wording.songs,
  isFullScreen: true,
  opensBeatWindow: true,
  isBeatWindowOnTop: true,
  style: BeatStyle.lcd,
  polyrhythmStyle: BeatStyle.classic,
);

/// As the Qt app writes it.
const _qtSettings = '''
[General]
soundSet=Wooden 3
obsHidden=true
alwaysOnTop=true
beatWindowAuto=true
beatWindowSubdivisionStyle=3
beatWindowPolyrhythmStyle=0
volume=15
terminology=Song
accentColor=#1d9a8a
''';

void main() {
  late Directory directory;
  late SettingsFolder folder;
  setUp(() {
    directory = Directory.systemTemp.createTempSync('sh4downome');
    folder = SettingsFolder(AppFolder(directory));
  });
  tearDown(() => directory.deleteSync(recursive: true));

  File file(String name) => File('${directory.path}/$name');
  List<String> files() => [
    for (final entry in directory.listSync()) entry.uri.pathSegments.last,
  ];

  test('everything comes back as it was saved', () async {
    await folder.save(const Settings());
    final changed = _changed.copyWith(ignoredUpdate: '5.0.1');
    await folder.save(changed);
    expect(files(), ['settings.json']);
    final loaded = await folder.load();
    expect(loaded.problem, isNull);
    expect(loaded.settings, changed);
  });

  test('without any file, the settings are as they start', () async {
    final loaded = await folder.load();
    expect(loaded.problem, isNull);
    expect(loaded.settings, const Settings());
  });

  test('the first time, the settings of the Qt app are read', () async {
    file('settings.ini').writeAsStringSync(_qtSettings);
    final loaded = await folder.load();
    expect(loaded.problem, isNull);
    // The Qt app is never full screen.
    expect(
      loaded.settings,
      _changed.copyWith(visualSyncMs: 0, isFullScreen: false),
    );

    await folder.save(const Settings());
    expect(file('settings.ini').readAsStringSync(), _qtSettings);
    expect((await folder.load()).settings, const Settings());
  });

  test("the Qt app's own red becomes that of the designs", () {
    for (final code in ['#960000', '#960000\r']) {
      final settings = readQtSettings('[General]\naccentColor=$code\n');
      expect(settings.accent, AppColors.accent);
    }
  });

  test("the Qt app's styles carry over, apart from those it starts with", () {
    Settings read(int style, int polyrhythmStyle) => readQtSettings(
      'beatWindowSubdivisionStyle=$style\n'
      'beatWindowPolyrhythmStyle=$polyrhythmStyle\n',
    );
    expect(read(0, 5), const Settings());
    expect(
      [for (var number = 1; number < 5; number++) read(number, 0).style],
      [BeatStyle.pulse, BeatStyle.sweep, BeatStyle.lcd, BeatStyle.stage],
    );
    expect(read(0, 0).polyrhythmStyle, BeatStyle.classic);
  });

  test('what the Qt app has wrong or not at all is left as it starts', () {
    const wrong = '''
soundSet=Gong
volume=101
terminology=Tune
accentColor=red
alwaysOnTop=1
beatWindowSubdivisionStyle=5
beatWindowPolyrhythmStyle=2
''';
    expect(readQtSettings(wrong), const Settings());
    expect(readQtSettings(''), const Settings());
  });

  test('a value that cannot be read is left as it starts', () {
    final json =
        jsonDecode(writeSettingsFile(_changed)) as Map<String, Object?>;
    json
      ..['sound'] = 'gong'
      ..['volume'] = -1
      ..['visualSyncMs'] = 501
      ..['accent'] = '#12345'
      ..['style'] = 'polyrhythm'
      ..['polyrhythmStyle'] = 'score'
      ..remove('wording');
    final settings = readSettingsFile(jsonEncode(json));
    expect(
      settings,
      _changed.copyWith(
        sound: SoundSet.default_,
        volumePercent: 90,
        visualSyncMs: 0,
        accent: AppColors.accent,
        wording: Wording.pieces,
        style: BeatStyle.dial,
        polyrhythmStyle: BeatStyle.dial,
      ),
    );
  });

  test('a damaged file is kept', () async {
    for (final damaged in ['', '{"version": 1, "sou', '{"version": 2}']) {
      file('settings.json').writeAsStringSync(damaged);
      final loaded = await folder.load();
      expect(loaded.settings, const Settings());
      expect(loaded.problem, startsWith('Your settings could not be read. '));
      final kept = files().singleWhere((name) => name.contains('before'));
      expect(kept, startsWith('settings before '));
      expect(loaded.problem, endsWith(kept));
      expect(file(kept).readAsStringSync(), damaged);
      file(kept).deleteSync();
    }
  });

  test('colour codes', () {
    expect(colourCode(const Color(0xFF1D9A8A)), '#1D9A8A');
    expect(colourCode(const Color(0xFF000000)), '#000000');
    expect(colourOf(' 1d9a8a '), const Color(0xFF1D9A8A));
    expect(colourOf('#1D9A8'), isNull);
    expect(colourOf('#1D9A8G'), isNull);
  });
}
