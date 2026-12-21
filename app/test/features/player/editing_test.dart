import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/features/player/section_row.dart';
import 'package:sh4downome/features/player/tempo_ruler.dart';
import 'package:sh4downome/shared/notation/notation.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

void main() {
  Future<FakeEngine> open(
    WidgetTester tester, {
    Size size = narrowWindow,
  }) async {
    final engine = FakeEngine(status: statusWith(section: designPiece.section));
    await openApp(tester, engine, size: size, piece: designPiece);
    return engine;
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pump();
    await tester.pump();
  }

  List<String> labels(WidgetTester tester) => [
    for (final row in tester.widgetList<SectionRow>(find.byType(SectionRow)))
      row.section.label,
  ];
  String chosen(WidgetTester tester) => tester
      .widgetList<SectionRow>(find.byType(SectionRow))
      .singleWhere((row) => row.isSelected)
      .section
      .label;

  testWidgets('the ruler follows a drag, one BPM for every line', (
    tester,
  ) async {
    final engine = await open(tester);
    await tester.drag(
      find.byType(TempoRuler),
      const Offset(-80, 0),
      touchSlopX: 0,
    );
    await tester.pump();
    expect(engine.commands.last, 'tempo 53');
    await tester.drag(
      find.byType(TempoRuler),
      const Offset(5000, 0),
      touchSlopX: 0,
    );
    await tester.pump();
    expect(engine.commands.last, 'tempo 1');
  });

  testWidgets('the wheel and the arrow keys change the tempo by one', (
    tester,
  ) async {
    final engine = await open(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(tester.getCenter(find.byType(TempoRuler)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -20)));
    await tester.pump();
    expect(engine.commands.last, 'tempo 44');

    Focus.of(
      tester.element(
        find
            .descendant(
              of: find.byType(TempoRuler),
              matching: find.byType(GestureDetector),
            )
            .first,
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(engine.commands.last, 'tempo 43');
  });

  testWidgets('a typed tempo is kept possible', (tester) async {
    final engine = await open(tester);
    await press(tester, 'Tempo: 43, type a value');
    await tester.enterText(find.byType(EditableText), '999');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(engine.commands.last, 'tempo 300');
  });

  testWidgets('choosing a section plays it', (tester) async {
    final engine = await open(tester);
    await tester.tap(find.text('Kinda Okay'));
    await tester.pump();
    expect(engine.commands, ['section Kinda Okay']);
    expect(chosen(tester), 'Kinda Okay');
    expect(find.text('110'), findsNWidgets(2), reason: 'dial and list');
  });

  testWidgets('sections are added, moved and removed', (tester) async {
    final engine = await open(tester, size: wideWindow);
    await press(tester, 'Add section');
    expect(labels(tester).take(3), ['Section 1', 'Section 9', 'Section 2']);
    expect(chosen(tester), 'Section 9');

    await press(tester, 'Move section up');
    expect(labels(tester).take(2), ['Section 9', 'Section 1']);
    await press(tester, 'Move section up');
    expect(labels(tester).first, 'Section 9', reason: 'already the first');

    await press(tester, 'Remove section');
    expect(labels(tester).first, 'Section 1');
    expect(labels(tester), hasLength(8));
    expect(engine.commands, ['section Section 9', 'section Section 1']);
  });

  testWidgets('a chosen section is scrolled to', (tester) async {
    await open(tester);
    await tester.tap(find.text('Section 7'));
    await tester.pump();
    await tester.pump();
    await press(tester, 'Add section');
    await tester.pump();
    final row = find.byWidgetPredicate(
      (widget) => widget is SectionRow && widget.isSelected,
    );
    final list = tester.getRect(find.byType(ListView));
    expect(tester.getRect(row).bottom, lessThanOrEqualTo(list.bottom));
    expect(tester.getRect(row).top, greaterThanOrEqualTo(list.top));
  });

  testWidgets('the polyrhythm is switched on and off', (tester) async {
    final engine = await open(tester);
    expect(find.bySemanticsLabel('Subdivision'), findsOneWidget);
    await press(tester, 'Polyrhythm: Off');
    expect(engine.status.section?.polyrhythm, isNotNull);
    expect(find.bySemanticsLabel('Subdivision'), findsNothing);
    expect(find.bySemanticsLabel('Polyrhythm: 3:2'), findsOneWidget);
    await press(tester, 'Polyrhythm: On');
    expect(engine.status.section?.polyrhythm, isNull);
    expect(find.bySemanticsLabel('Subdivision'), findsOneWidget);
    expect(find.bySemanticsLabel('Polyrhythm: 3:2'), findsNothing);
  });

  testWidgets('the ratio of a polyrhythm opens Rhythm at Polyrhythm', (
    tester,
  ) async {
    await open(tester);
    await press(tester, 'Polyrhythm: Off');
    await press(tester, 'Polyrhythm: 3:2');
    expect(find.text('Main beats'), findsOneWidget);
  });

  testWidgets('a section with a polyrhythm shows its ratio in the list', (
    tester,
  ) async {
    await open(tester);
    final row = find.byWidgetPredicate(
      (widget) => widget is SectionRow && widget.isSelected,
    );
    expect(find.descendant(of: row, matching: find.text('3:2')), findsNothing);
    await press(tester, 'Polyrhythm: Off');
    expect(
      find.descendant(of: row, matching: find.text('3:2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.byType(Notation)),
      findsNothing,
    );
  });
}
