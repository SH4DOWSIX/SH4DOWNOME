import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/settings.dart';
import 'package:sh4downome/data/settings_editor.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/beat_window/beat_window_screen.dart';
import 'package:sh4downome/features/pattern_editor/pattern_editor_screen.dart';
import 'package:sh4downome/features/rhythm/rhythm_screen.dart';
import 'package:sh4downome/shared/theme.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';
import '../support/real_engine.dart';

/// Android's back gesture does what X does.
void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  Finder labelled(Pattern label) => find.bySemanticsLabel(label).last;

  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.ensureVisible(labelled(label));
    await tester.tap(labelled(label));
    await tester.pumpAndSettle();
  }

  /// What Android asks of the app when the back gesture is made, and what the app tells Android.
  Future<List<MethodCall>> listenToAndroid(WidgetTester tester) async {
    final told = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        told.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    return told;
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  bool isShown(Finder finder) => finder.evaluate().isNotEmpty;

  Settings settingsOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MainWindow)))
          .read(settingsProvider);

  testWidgets('with nothing open, back is left to Android', (tester) async {
    final told = await listenToAndroid(tester);
    await openApp(tester, FakeEngine(), piece: designPiece);
    await goBack(tester);
    expect(told.map((call) => call.method), contains('SystemNavigator.pop'));
    expect(find.text('Sections'), findsOneWidget);
  });

  testWidgets(
    'Android is told that the app takes back while a screen is open',
    (tester) async {
      final told = await listenToAndroid(tester);
      // Until then, Flutter tells Android nothing.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await openApp(tester, FakeEngine(), piece: designPiece);
      await tester.pumpAndSettle();
      bool? takesBack() =>
          told
                  .lastWhere(
                    (call) =>
                        call.method ==
                        'SystemNavigator.setFrameworkHandlesBack',
                  )
                  .arguments
              as bool?;

      await press(tester, 'Settings');
      expect(takesBack(), isTrue);
      await goBack(tester);
      expect(takesBack(), isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('back closes a screen of Settings, then puts Settings back', (
    tester,
  ) async {
    await openApp(tester, FakeEngine(), piece: designPiece);
    await press(tester, 'Settings');
    await press(tester, 'Accent: Green');
    await press(tester, 'Click sound: Default');
    expect(find.text('Click sound'), findsOneWidget);

    await goBack(tester);
    expect(find.text('Settings'), findsOneWidget);
    expect(settingsOf(tester).accent, AppColors.accentChoices['Green']);

    await goBack(tester);
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Sections'), findsOneWidget);
    expect(settingsOf(tester).accent, AppColors.accent, reason: 'as X does');
  });

  testWidgets('back closes the pattern editor, then Rhythm', (tester) async {
    final engine = FakeEngine(
      status: statusWith(section: designPiece.section),
      music: music,
    );
    await openApp(tester, engine, piece: designPiece);
    await press(tester, RegExp('^Time: '));
    await press(tester, 'Subdivision');
    final before = engine.status.section!;
    await press(tester, 'New pattern');
    await press(tester, 'Add eighth note');
    expect(engine.status.section!.isCustom, isTrue);

    await goBack(tester);
    expect(isShown(find.byType(PatternEditorScreen)), isFalse);
    expect(isShown(find.byType(RhythmScreen)), isTrue);

    await goBack(tester);
    expect(isShown(find.byType(RhythmScreen)), isFalse);
    expect(engine.status.section!.notes, before.notes, reason: 'as X does');
  });

  testWidgets(
    'back closes the styles of the Beat Window, then the Beat Window',
    (tester) async {
      await openApp(tester, FakeEngine(), piece: designPiece);
      await tester.pumpAndSettle();
      await press(tester, 'Beat Window');
      await press(tester, 'Style: Dial');
      expect(find.text('Sweep'), findsOneWidget);

      await goBack(tester);
      expect(find.text('Sweep'), findsNothing);
      expect(isShown(find.byType(BeatWindowScreen)), isTrue);

      await goBack(tester);
      expect(isShown(find.byType(BeatWindowScreen)), isFalse);
      expect(find.text('Sections'), findsOneWidget);
    },
  );

  testWidgets('back closes a question, and nothing is made', (tester) async {
    final store = FakeStore();
    await openApp(tester, FakeEngine(), piece: designPiece, store: store);
    await press(tester, 'New piece');
    expect(find.text('Cancel'), findsOneWidget);

    await goBack(tester);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Sections'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(store.saved, isEmpty);
  });
}
