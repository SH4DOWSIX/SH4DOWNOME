import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/player/section_row.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

void main() {
  Future<FakeEngine> open(
    WidgetTester tester, {
    Size size = narrowWindow,
    Status? status,
  }) async {
    final engine = FakeEngine(
      status: status ?? statusWith(section: designPiece.section),
    );
    await openApp(tester, engine, size: size, piece: designPiece);
    return engine;
  }

  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
    await tester.pump();
  }

  Future<void> ctrlKey(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    await tester.pumpAndSettle();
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

  testWidgets('Space starts and stops', (tester) async {
    final engine = await open(tester);
    await key(tester, LogicalKeyboardKey.space);
    expect(find.text('Stop'), findsOneWidget);
    await key(tester, LogicalKeyboardKey.space);
    expect(engine.commands, ['start', 'stop']);
  });

  testWidgets('Space starts and stops, also after a button was pressed', (
    tester,
  ) async {
    final engine = await open(tester);
    await tester.tap(find.text('Start'));
    await tester.pump();
    await key(tester, LogicalKeyboardKey.space);
    expect(engine.commands, ['start', 'stop']);
  });

  testWidgets('Up and Down choose a section, as far as there are any', (
    tester,
  ) async {
    final engine = await open(tester);
    await key(tester, LogicalKeyboardKey.arrowUp);
    expect(chosen(tester), 'Section 1');
    await key(tester, LogicalKeyboardKey.arrowDown);
    await key(tester, LogicalKeyboardKey.arrowDown);
    expect(chosen(tester), 'Section 3');
    await key(tester, LogicalKeyboardKey.arrowUp);
    expect(chosen(tester), 'Section 2');
    expect(engine.commands, [
      'section Section 2',
      'section Section 3',
      'section Section 2',
    ]);
  });

  testWidgets('Ctrl with Up and Down moves the chosen section', (tester) async {
    final engine = await open(tester);
    await ctrlKey(tester, LogicalKeyboardKey.arrowUp);
    await ctrlKey(tester, LogicalKeyboardKey.arrowDown);
    await ctrlKey(tester, LogicalKeyboardKey.arrowDown);
    expect(labels(tester).take(3), ['Section 2', 'Section 3', 'Section 1']);
    expect(chosen(tester), 'Section 1');
    expect(engine.commands, isEmpty, reason: 'the same section goes on');
  });

  testWidgets('the sections stay as they are while the speed trainer runs', (
    tester,
  ) async {
    final engine = await open(
      tester,
      status: statusWith(
        section: designPiece.section,
        isPlaying: true,
        practice: const Practice(
          hasCountIn: false,
          speedTrainer: SpeedTrainer(
            barsPerStep: 4,
            stepBpm: 2,
            highestBpm: 180,
          ),
        ),
      ),
    );
    await key(tester, LogicalKeyboardKey.arrowDown);
    await ctrlKey(tester, LogicalKeyboardKey.arrowDown);
    expect(labels(tester).first, 'Section 1');
    expect(chosen(tester), 'Section 1');
    await key(tester, LogicalKeyboardKey.space);
    expect(engine.commands, ['stop']);
  });

  for (final (name, size) in [('narrow', narrowWindow), ('wide', wideWindow)]) {
    testWidgets('in a $name window, Space works in a screen over the main one, '
        'and the arrow keys leave the sections alone', (tester) async {
      final engine = await open(tester, size: size);
      await press(tester, find.bySemanticsLabel('Settings'));
      await key(tester, LogicalKeyboardKey.space);
      await key(tester, LogicalKeyboardKey.arrowDown);
      await key(tester, LogicalKeyboardKey.space);
      expect(engine.commands, ['start', 'stop']);

      await press(tester, find.text('Done'));
      await key(tester, LogicalKeyboardKey.space);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(chosen(tester), 'Section 2', reason: 'Settings is closed');
      expect(engine.commands, ['start', 'stop', 'start', 'section Section 2']);
    });
  }

  testWidgets('while typing, the keys are for the text', (tester) async {
    final engine = await open(tester);
    await press(tester, find.bySemanticsLabel(RegExp('^Piece: ')));
    await tester.showKeyboard(find.byType(EditableText).first);
    await key(tester, LogicalKeyboardKey.space);
    await key(tester, LogicalKeyboardKey.arrowDown);
    expect(engine.commands, isEmpty);
  });

  testWidgets('Space starts and stops in the Beat Window inside the app', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, find.bySemanticsLabel('Beat Window'));
    await key(tester, LogicalKeyboardKey.space);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await key(tester, LogicalKeyboardKey.space);
    expect(engine.commands, ['start', 'stop']);
  });
}
