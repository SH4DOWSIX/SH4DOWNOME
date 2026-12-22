import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/data/settings_editor.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/pieces/pieces_screen.dart';
import 'package:sh4downome/shared/theme.dart';
import 'package:sh4downome/shared/window_frame.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

/// From the right edge of a slider into it.
const _inside = Offset(1, 0);

void main() {
  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pump();
    await tester.pump();
  }

  Future<FakeEngine> open(
    WidgetTester tester, {
    Settings settings = const Settings(),
    bool hasSystemBars = false,
  }) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(
      tester,
      engine,
      piece: designPiece,
      settings: settings,
      overrides: [hasSystemBarsProvider.overrideWithValue(hasSystemBars)],
    );
    await press(tester, 'Settings');
    engine.commands.clear();
    return engine;
  }

  Settings settingsOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MainWindow)))
          .read(settingsProvider);

  testWidgets('it shows the settings as they are', (tester) async {
    await open(
      tester,
      settings: const Settings(
        sound: SoundSet.wooden2,
        visualSyncMs: 120,
        wording: Wording.presets,
      ),
    );
    for (final label in [
      'Click sound: Wooden 2',
      'Volume',
      'Visual sync',
      'Call them: Presets',
      'Open when playback starts',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    expect(find.text('90'), findsOneWidget);
    expect(find.text('120 ms'), findsOneWidget);
  });

  testWidgets('a sound is heard when it is chosen, and stays chosen', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'Click sound: Default');
    expect(find.text('Click sound'), findsOneWidget);
    await press(tester, 'Cowbell');
    await press(tester, 'Metal');
    expect(engine.commands, ['try sound cowbell', 'try sound metal']);
    await press(tester, 'Close');
    expect(find.bySemanticsLabel('Click sound: Metal'), findsOneWidget);
    await press(tester, 'Done');
    expect(settingsOf(tester).sound, SoundSet.metal);
  });

  testWidgets('choosing what to call them goes back to Settings', (
    tester,
  ) async {
    await open(tester);
    await press(tester, 'Call them: Pieces');
    await press(tester, 'Songs');
    expect(find.bySemanticsLabel('Call them: Songs'), findsOneWidget);
    expect(settingsOf(tester).wording, Wording.songs);
  });

  testWidgets('each kind of rhythm has its style, from those that fit', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'Style: Dial');
    expect(find.text('Score'), findsOneWidget);
    expect(find.text('Polyrhythm'), findsNothing);
    await press(tester, 'Stage');
    expect(find.bySemanticsLabel('Style: Stage'), findsOneWidget);

    await press(tester, 'With a polyrhythm: Dial');
    expect(find.text('Style with a polyrhythm'), findsOneWidget);
    expect(find.text('Score'), findsNothing);
    await press(tester, 'Polyrhythm');
    expect(
      find.bySemanticsLabel('With a polyrhythm: Polyrhythm'),
      findsOneWidget,
    );
    expect(settingsOf(tester).style, BeatStyle.stage);
    expect(settingsOf(tester).polyrhythmStyle, BeatStyle.polyrhythm);
    expect(engine.status.style, BeatStyle.stage, reason: 'for its own window');
    expect(engine.status.polyrhythmStyle, BeatStyle.polyrhythm);
  });

  testWidgets('an accent colour is shown at once', (tester) async {
    await open(tester);
    await press(tester, 'Accent: Blue');
    expect(settingsOf(tester).accent, AppColors.accentChoices['Blue']);
  });

  testWidgets('an accent colour of one\'s own can be typed or made', (
    tester,
  ) async {
    await open(tester);
    await press(tester, 'Accent: custom colour');
    expect(find.text('Accent colour'), findsOneWidget);
    expect(find.text('#D0252B'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), '#1d9a8a');
    await tester.pump();
    expect(settingsOf(tester).accent, const Color(0xFF1D9A8A));
    await tester.enterText(find.byType(EditableText), '#1d9a');
    await tester.pump();
    expect(settingsOf(tester).accent, const Color(0xFF1D9A8A));

    // Full brightness, and no strength: white.
    final brightness = find.bySemanticsLabel('Brightness');
    await tester.tapAt(tester.getRect(brightness).centerRight - _inside);
    final strength = find.bySemanticsLabel('Strength');
    await tester.tapAt(tester.getRect(strength).centerLeft);
    await tester.pump();
    expect(settingsOf(tester).accent, const Color(0xFFFFFFFF));
    expect(find.text('#FFFFFF'), findsOneWidget);

    await press(tester, 'Close');
    expect(settingsOf(tester).accent, AppColors.accent);
    await press(tester, 'Accent: custom colour');
    await tester.enterText(find.byType(EditableText), '1D9A8A');
    await press(tester, 'Done');
    expect(find.bySemanticsLabel('Accent: custom colour'), findsOneWidget);
    expect(settingsOf(tester).accent, const Color(0xFF1D9A8A));
  });

  testWidgets('X puts everything back, and Done keeps it', (tester) async {
    const before = Settings(volumePercent: 40, isBeatWindowOnTop: true);
    final engine = await open(tester, settings: before);
    await press(tester, 'Click sound: Default');
    await press(tester, 'Drum');
    await press(tester, 'Close');
    await press(tester, 'Accent: Green');
    await press(tester, 'Style: Dial');
    await press(tester, 'Sweep');
    await press(tester, 'Open when playback starts');
    await press(tester, 'Open in its own window');
    await press(tester, 'Always on top');
    final volume = find.bySemanticsLabel('Volume').first;
    await tester.tapAt(tester.getRect(volume).centerRight - _inside);
    await tester.pump();
    final visualSync = find.bySemanticsLabel('Visual sync');
    await tester.tapAt(tester.getRect(visualSync).center);
    await tester.pump();
    expect(settingsOf(tester).visualSyncMs, isNot(0));
    engine.commands.clear();

    await press(tester, 'Close');
    expect(settingsOf(tester), before);
    expect(engine.commands, [
      'sound default_',
      'volume 40',
      'on top true',
      'close beat window',
    ]);

    await press(tester, 'Settings');
    await press(tester, 'Accent: Green');
    await press(tester, 'Done');
    expect(settingsOf(tester).accent, AppColors.accentChoices['Green']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('the wording is used wherever they are named', (tester) async {
    await open(tester, settings: const Settings(wording: Wording.songs));
    await press(tester, 'Done');
    expect(find.bySemanticsLabel('Song: 16th 4/4'), findsOneWidget);
    expect(find.bySemanticsLabel('New song'), findsOneWidget);
    await press(tester, 'Song: 16th 4/4');
    expect(find.text('Songs'), findsOneWidget);
    expect(find.bySemanticsLabel('Search songs'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PiecesScreen),
        matching: find.bySemanticsLabel('New song'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the accent colour is told to the engine for the Beat Window', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, 'Accent: Violet');
    expect(engine.status.accentRgb, 0x8250DF);
    final visualSync = find.bySemanticsLabel('Visual sync');
    await tester.tapAt(tester.getRect(visualSync).centerRight - _inside);
    await tester.pump();
    expect(engine.status.visualSyncMs, Settings.mostVisualSyncMs);
    expect(
      Accent.of(tester.element(find.text('Settings'))),
      const Color(0xFF8250DF),
    );
  });

  testWidgets('Shortcuts lists the keys, and X goes back to Settings', (
    tester,
  ) async {
    await open(tester);
    await tester.ensureVisible(find.bySemanticsLabel('Shortcuts'));
    await press(tester, 'Shortcuts');
    expect(find.text('Keyboard shortcuts'), findsOneWidget);
    expect(find.bySemanticsLabel('Start or stop\nSpace'), findsOneWidget);
    expect(find.text('Ctrl+Down'), findsOneWidget);
    await press(tester, 'Close');
    expect(find.text('Settings'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  /// The modes the app asked Android for, such as `SystemUiMode.immersiveSticky`.
  List<String> recordSystemBars(WidgetTester tester) {
    final modes = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
          modes.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    return modes;
  }

  testWidgets('full screen is off at first, and hides the bars once on', (
    tester,
  ) async {
    final modes = recordSystemBars(tester);
    await open(tester, hasSystemBars: true);
    expect(modes, ['SystemUiMode.edgeToEdge']);
    expect(settingsOf(tester).isFullScreen, isFalse);
    await press(tester, 'Full screen');
    expect(modes.last, 'SystemUiMode.immersiveSticky');
    await press(tester, 'Done');
    expect(settingsOf(tester).isFullScreen, isTrue);
  });

  testWidgets('X shows the bars again', (tester) async {
    final modes = recordSystemBars(tester);
    await open(tester, hasSystemBars: true);
    await press(tester, 'Full screen');
    await press(tester, 'Close');
    expect(modes.last, 'SystemUiMode.edgeToEdge');
    expect(settingsOf(tester).isFullScreen, isFalse);
  });

  testWidgets('full screen starts as it was left', (tester) async {
    final modes = recordSystemBars(tester);
    await open(
      tester,
      settings: const Settings(isFullScreen: true),
      hasSystemBars: true,
    );
    expect(modes, ['SystemUiMode.immersiveSticky']);
  });

  testWidgets('Windows has no row for full screen', (tester) async {
    final modes = recordSystemBars(tester);
    await open(tester);
    expect(find.bySemanticsLabel('Full screen'), findsNothing);
    expect(modes, isEmpty);
  });

  testWidgets('phones have no row for keyboard shortcuts', (tester) async {
    await open(tester);
    expect(find.text('Keyboard'), findsNothing);
    expect(find.bySemanticsLabel('Shortcuts'), findsNothing);
  });
}
