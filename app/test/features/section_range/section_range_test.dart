import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/data/piece_editor.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/player/section_row.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

void main() {
  Future<FakeEngine> open(
    WidgetTester tester, {
    Size size = narrowWindow,
  }) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(tester, engine, size: size, piece: designPiece);
    await press(tester, 'Add section range');
    engine.commands.clear();
    return engine;
  }

  Piece piece(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MainWindow)))
          .read(pieceProvider);

  List<(String, int)> sections(WidgetTester tester) => [
    for (final section in piece(tester).sections) (section.label, section.bpm),
  ];

  String chosen(WidgetTester tester) => piece(tester).section.label;

  Future<void> type(WidgetTester tester, String field, String text) async {
    await tester.tap(find.bySemanticsLabel(RegExp('^$field: .*type a value')));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  testWidgets('it offers seven sections from the chosen one, as designed', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Up to'), findsOneWidget);
    expect(find.bySemanticsLabel('Add 7 sections'), findsOneWidget);
    expect(
      find.bySemanticsLabel('8 sections rising from 43 to 78 BPM'),
      findsOneWidget,
    );
    expect(
      find.text(
        'New sections copy the time signature, rhythm and accents of Section\u00A01.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Add puts a rising range above the chosen section, which stays chosen',
    (tester) async {
      final engine = await open(tester);
      await press(tester, 'Add 7 sections');
      expect(sections(tester).take(9), [
        ('Section 15', 78),
        ('Section 14', 73),
        ('Section 13', 68),
        ('Section 12', 63),
        ('Section 11', 58),
        ('Section 10', 53),
        ('Section 9', 48),
        ('Section 1', 43),
        ('Section 2', 118),
      ]);
      expect(chosen(tester), 'Section 1');
      expect(find.text('Add section range'), findsNothing);
      // What plays is the same.
      expect(engine.commands, isEmpty);
    },
  );

  testWidgets('a new start becomes the tempo of the chosen section', (
    tester,
  ) async {
    final engine = await open(tester);
    await type(tester, 'From', '60');
    expect(engine.commands, isEmpty);
    await press(tester, 'Add 3 sections');
    expect(sections(tester).take(4), [
      ('Section 11', 75),
      ('Section 10', 70),
      ('Section 9', 65),
      ('Section 1', 60),
    ]);
    expect(engine.commands, ['tempo 60']);
  });

  testWidgets('below the start, the range goes down below it', (tester) async {
    await open(tester);
    await type(tester, 'Up to', '30');
    expect(find.text('Down to'), findsOneWidget);
    await type(tester, 'In steps of', '4');
    await press(tester, 'Add 3 sections');
    expect(sections(tester).take(4), [
      ('Section 1', 43),
      ('Section 9', 39),
      ('Section 10', 35),
      ('Section 11', 31),
    ]);
  });

  testWidgets('one step gives one section', (tester) async {
    await open(tester);
    await type(tester, 'Up to', '48');
    await press(tester, 'Add 1 section');
    expect(sections(tester).take(2), [('Section 9', 48), ('Section 1', 43)]);
  });

  testWidgets('with nothing to add, Add cannot be pressed', (tester) async {
    await open(tester);
    await type(tester, 'Up to', '47');
    await press(tester, 'Add 0 sections');
    expect(find.text('Add section range'), findsOneWidget);
    expect(sections(tester), hasLength(designPiece.sections.length));
  });

  testWidgets('the cross and Escape leave the piece as it was', (tester) async {
    final engine = await open(tester);
    await type(tester, 'From', '60');
    await press(tester, 'Close');
    expect(sections(tester), [
      for (final section in designPiece.sections) (section.label, section.bpm),
    ]);
    await press(tester, 'Add section range');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Add section range'), findsNothing);
    expect(engine.commands, isEmpty);
  });

  testWidgets('in a wide window, it takes the place of the sections', (
    tester,
  ) async {
    await open(tester, size: wideWindow);
    expect(find.byType(SectionRow), findsNothing);
    expect(find.text('Start'), findsOneWidget);
    await press(tester, 'Add 7 sections');
    expect(find.byType(SectionRow), findsWidgets);
  });

  testWidgets('it cannot add while the speed trainer runs', (tester) async {
    final engine = await open(tester);
    engine.start(
      const Practice(
        hasCountIn: false,
        speedTrainer: SpeedTrainer(barsPerStep: 4, stepBpm: 2, highestBpm: 180),
      ),
    );
    await tester.pump();
    await tester.pump();
    await press(tester, 'Add 7 sections');
    expect(find.text('Add section range'), findsOneWidget);
  });

  for (final textScale in [1.0, 1.5]) {
    testWidgets('everything fits a low window, with text of $textScale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await open(tester, size: const Size(360, 520));
      expect(tester.takeException(), isNull);
      expect(
        find.bySemanticsLabel('Add 7 sections').hitTestable(),
        findsOneWidget,
      );
    });
  }
}

Future<void> press(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).last, warnIfMissed: false);
  await tester.pump();
  await tester.pump();
}
