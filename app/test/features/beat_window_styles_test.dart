import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/data/settings_editor.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/beat_window/classic_style.dart';
import 'package:sh4downome/features/beat_window/dial_style.dart';
import 'package:sh4downome/features/beat_window/polyrhythm_style.dart';
import 'package:sh4downome/features/beat_window/pulse_style.dart';
import 'package:sh4downome/shared/controls/choice_row.dart';
import 'package:sh4downome/shared/theme.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';
import '../support/real_engine.dart';

Note _noteOf(NoteValue value, {Stroke stroke = Stroke.normal, int? tuplet}) =>
    Note(value: value, isDotted: false, tuplet: tuplet, stroke: stroke);

/// The rhythms that a style may have to draw, in a time signature, as a custom pattern, as
/// tuplets, and as polyrhythms over the bar and in every beat.
final _rhythms = <String, Section>{
  '16ths in 4/4': designPiece.section,
  'triplets in 32/4': sectionWith(
    beats: 32,
    notes: [
      for (var note = 0; note < 3; note++) _noteOf(NoteValue.eighth, tuplet: 3),
    ],
  ),
  'a long custom pattern': sectionWith(
    notes: [
      for (var note = 0; note < 70; note++)
        _noteOf(
          NoteValue.sixtyFourth,
          stroke: note % 5 == 0 ? Stroke.rest : Stroke.normal,
        ),
    ],
  ).copyWith(isCustom: true),
  '3:2 over the bar': designPiece.section.withPolyrhythm(
    const Polyrhythm(main: 3, secondary: 2, isPerBeat: false),
  ),
  '16:15 in every beat': designPiece.section.withPolyrhythm(
    const Polyrhythm(main: 16, secondary: 15, isPerBeat: true),
  ),
};

void main() {
  late Engine music;
  setUpAll(() async {
    music = await loadRealEngine();
    _rhythms['one note a beat in 7/8'] = sectionWith(
      beats: 7,
      notes: music.subdivisionsIn(7, 8).first.notes,
    ).copyWith(timeBottom: 8);
  });

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pump();
    await tester.pump();
  }

  Settings settingsOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MainWindow)))
          .read(settingsProvider);

  Future<FakeEngine> openOwnWindow(
    WidgetTester tester, {
    Section? section,
    BeatStyle style = BeatStyle.dial,
    BeatStyle polyrhythmStyle = BeatStyle.dial,
    bool isPlaying = false,
  }) async {
    const window = MethodChannel('sh4downome/beat_window');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(window, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(window, null));
    final engine = FakeEngine(
      music: music,
      status: statusWith(
        section: section ?? designPiece.section,
        style: style,
        polyrhythmStyle: polyrhythmStyle,
        isPlaying: isPlaying,
      ),
    );
    await openApp(
      tester,
      engine,
      app: const BeatWindow(),
      size: const Size(390, 680),
    );
    await tester.pump();
    return engine;
  }

  testWidgets('the style is chosen inside the app, from what fits', (
    tester,
  ) async {
    await openApp(tester, FakeEngine(), piece: designPiece);
    await press(tester, 'Beat Window');
    await press(tester, 'Style: Dial');
    for (final style in plainStyles) {
      expect(find.text(styleNames[style]!), findsOneWidget);
    }
    expect(find.text('Polyrhythm'), findsNothing);
    await press(tester, 'Pulse');
    expect(find.text('Style: Pulse'), findsOneWidget);
    expect(find.byType(PulseStyle), findsOneWidget);
    expect(settingsOf(tester).style, BeatStyle.pulse);
    expect(settingsOf(tester).polyrhythmStyle, BeatStyle.dial);

    // X goes back to the Beat Window as it was.
    await press(tester, 'Style: Pulse');
    await press(tester, 'Close');
    expect(find.byType(PulseStyle), findsOneWidget);
  });

  testWidgets('a polyrhythm has a style of its own', (tester) async {
    final poly = _rhythms['3:2 over the bar']!;
    final engine = FakeEngine(status: statusWith(section: poly));
    await openApp(
      tester,
      engine,
      piece: Piece(name: designPiece.name, sections: [poly]),
      settings: const Settings(style: BeatStyle.lcd),
    );
    await press(tester, 'Beat Window');
    await press(tester, 'Style: Dial');
    expect(find.text('Style with a polyrhythm'), findsOneWidget);
    expect(find.byType(ChoiceRow), findsNWidgets(polyrhythmStyles.length));
    await press(tester, 'Polyrhythm');
    expect(find.byType(PolyrhythmStyle), findsOneWidget);
    expect(settingsOf(tester).polyrhythmStyle, BeatStyle.polyrhythm);
    expect(settingsOf(tester).style, BeatStyle.lcd);
  });

  testWidgets('its own window follows the styles of the main one', (
    tester,
  ) async {
    final engine = await openOwnWindow(tester, style: BeatStyle.classic);
    expect(find.byType(ClassicStyle), findsOneWidget);
    expect(find.textContaining('Style'), findsNothing, reason: 'no buttons');

    engine.changeLook(
      accentRgb: 0,
      visualSyncMs: 0,
      style: BeatStyle.pulse,
      polyrhythmStyle: BeatStyle.polyrhythm,
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(PulseStyle), findsOneWidget);

    engine.changeSection(_rhythms['3:2 over the bar']!);
    await tester.pump();
    await tester.pump();
    expect(find.byType(PolyrhythmStyle), findsOneWidget);
  });

  testWidgets('a style that cannot draw the rhythm gives way to the Dial', (
    tester,
  ) async {
    await openOwnWindow(
      tester,
      section: _rhythms['3:2 over the bar'],
      style: BeatStyle.score,
      polyrhythmStyle: BeatStyle.score,
    );
    expect(find.byType(DialStyle), findsOneWidget);
  });

  for (final style in [BeatStyle.pulse, BeatStyle.stage]) {
    testWidgets('${styleNames[style]} shows every beat as it is heard', (
      tester,
    ) async {
      final engine = await openOwnWindow(tester, style: style, isPlaying: true);
      for (final (note, beat) in [(0, 1), (5, 2), (8, 3), (15, 4)]) {
        engine
          ..time = 1000 * note
          ..report(beatAt(1000 * note, note: note));
        await tester.pump();
        await tester.pump();
        expect(find.bySemanticsLabel('Beat $beat'), findsOneWidget);
      }
    });
  }

  testWidgets('the Stage flashes on the beat, then goes dark', (tester) async {
    Color background() => tester
        .widget<ColoredBox>(
          find
              .ancestor(
                of: find.byType(StageStyle),
                matching: find.byType(ColoredBox),
              )
              .first,
        )
        .color;
    final engine = await openOwnWindow(
      tester,
      style: BeatStyle.stage,
      isPlaying: true,
    );
    expect(background(), AppColors.beatWindow, reason: 'nothing heard yet');
    engine.report(beatAt(0, note: 0));
    await tester.pump();
    await tester.pump();
    expect(background(), const Color(0xFFB81D22));
    await tester.pump(const Duration(milliseconds: 200));
    expect(background(), AppColors.beatWindow);
  });

  for (final style in BeatStyle.values) {
    testWidgets(
      '${styleNames[style]} draws every rhythm, stopped and playing',
      (tester) async {
        for (final MapEntry(key: name, value: section) in _rhythms.entries) {
          final bar = music.barOf(section);
          final engine = await openOwnWindow(
            tester,
            section: section,
            style: style,
            polyrhythmStyle: style,
            isPlaying: true,
          );
          expect(tester.takeException(), isNull, reason: '$name, stopped');
          for (final note in [0, bar.notes.length ~/ 2, bar.notes.length - 1]) {
            engine
              ..time = 1000 + note
              ..report(beatAt(1000 + note, note: note));
            await tester.pump();
            await tester.pump();
            expect(tester.takeException(), isNull, reason: '$name, note $note');
          }
        }
      },
    );
  }

  group('each style looks as designed', () {
    /// As in the design: the second note of the second beat.
    Future<void> hearDesignNote(WidgetTester tester, FakeEngine engine) async {
      engine
        ..time = 48000000
        ..report(beatAt(48000000, note: 5, bpm: 43));
      for (var frame = 0; frame < 3; frame++) {
        await tester.pump();
      }
    }

    for (final style in BeatStyle.values) {
      final isPolyrhythm = style == BeatStyle.polyrhythm;
      testWidgets(styleNames[style]!, (tester) async {
        final engine = await openOwnWindow(
          tester,
          section: isPolyrhythm
              ? _rhythms['3:2 over the bar']
              : designPiece.section,
          style: style,
          polyrhythmStyle: style,
          isPlaying: true,
        );
        if (isPolyrhythm) {
          engine
            ..time = 1000
            ..report(beatAt(1000, note: 0, bpm: 43));
          for (var frame = 0; frame < 3; frame++) {
            await tester.pump();
          }
        } else {
          await hearDesignNote(tester, engine);
        }
        await expectLater(
          find.byType(BeatWindow),
          matchesGoldenFile('../images/beat_window_${style.name}.png'),
        );
      });
    }

    testWidgets('Dial lights the polyrhythm clicks heard last', (tester) async {
      final engine = await openOwnWindow(
        tester,
        section: _rhythms['3:2 over the bar'],
        style: BeatStyle.dial,
        polyrhythmStyle: BeatStyle.dial,
        isPlaying: true,
      );
      // The second of the three main clicks. The first of the two others was heard last.
      engine
        ..time = 1000
        ..report(beatAt(1000, note: 1, bpm: 43));
      for (var frame = 0; frame < 3; frame++) {
        await tester.pump();
      }
      await expectLater(
        find.byType(BeatWindow),
        matchesGoldenFile('../images/beat_window_dial_polyrhythm.png'),
      );
    });
  });
}
