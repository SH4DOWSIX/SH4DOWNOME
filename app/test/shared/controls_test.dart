import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/shared/controls/buttons.dart';
import 'package:sh4downome/shared/controls/setting_row.dart';
import 'package:sh4downome/shared/controls/sheet.dart';
import 'package:sh4downome/shared/controls/stepper.dart';
import 'package:sh4downome/shared/controls/text_entry.dart';
import 'package:sh4downome/shared/controls/value_slider.dart';
import 'package:sh4downome/shared/window_frame.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
    WindowFrame(
      title: 'Test',
      child: Center(child: child),
    ),
  );

  group('a stepper', () {
    Future<List<int>> open(WidgetTester tester, {int value = 4}) async {
      final changes = <int>[];
      await show(
        tester,
        Stepper(
          label: 'Every',
          value: value,
          min: 1,
          max: 99,
          unit: 'bars',
          onChanged: changes.add,
        ),
      );
      return changes;
    }

    testWidgets('goes up and down by one', (tester) async {
      final changes = await open(tester);
      await tester.tap(find.bySemanticsLabel('More: Every'));
      await tester.tap(find.bySemanticsLabel('Less: Every'));
      expect(changes, [5, 3]);
    });

    testWidgets('stops at its limits', (tester) async {
      final changes = await open(tester, value: 1);
      await tester.tap(find.bySemanticsLabel('Less: Every'));
      expect(changes, isEmpty);
    });

    Future<void> type(WidgetTester tester, String text) async {
      await tester.tap(find.bySemanticsLabel('Every: 4 bars, type a value'));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), text);
      await tester.pump();
    }

    testWidgets('takes a typed number, and keeps it possible', (tester) async {
      final changes = await open(tester);
      await type(tester, '0');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await type(tester, '12');
      await tester.tapAt(Offset.zero);
      await tester.pump();
      expect(changes, [1, 12]);
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('keeps the old number after Escape or nothing', (tester) async {
      final changes = await open(tester);
      await type(tester, '12');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await type(tester, '');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(changes, isEmpty);
    });
  });

  testWidgets('a slider follows the mouse, the arrow keys and its ends', (
    tester,
  ) async {
    final changes = <int>[];
    await show(
      tester,
      SizedBox(
        width: 214,
        child: ValueSlider(
          label: 'Volume',
          value: 50,
          min: 0,
          max: 100,
          onChanged: changes.add,
        ),
      ),
    );
    final left = tester.getTopLeft(find.byType(ValueSlider));
    await tester.tapAt(left + const Offset(7 + 2 * 20, 18));
    await tester.tapAt(left + const Offset(213, 18));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(changes, [20, 100, 51, 49]);
  });

  testWidgets('a switch says what it is and whether it is on', (tester) async {
    final semantics = tester.ensureSemantics();
    final changes = <bool>[];
    await show(
      tester,
      SwitchRow(label: 'Always on top', isOn: true, onChanged: changes.add),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Always on top')),
      isSemantics(isButton: true, isToggled: true, hasTapAction: true),
    );
    await tester.tap(find.byType(SwitchRow));
    expect(changes, [false]);
    semantics.dispose();
  });

  testWidgets('a button shows its name when the mouse stays on it', (
    tester,
  ) async {
    await show(
      tester,
      IconButton(icon: .plus, label: 'New piece', onPressed: () {}),
    );
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(IconButton)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('New piece'), findsOneWidget);
    await mouse.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('text is typed where the mouse is pressed', (tester) async {
    final text = TextEditingController(text: 'Etude in E');
    addTearDown(text.dispose);
    await show(
      tester,
      SizedBox(
        width: 200,
        child: TextEntry(controller: text, label: 'Name'),
      ),
    );
    await tester.tapAt(
      tester.getTopLeft(find.byType(TextEntry)) + const Offset(1, 10),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.testTextInput.isVisible, isTrue);
    expect(text.selection, const TextSelection.collapsed(offset: 0));
  });

  testWidgets('a sheet closes with its cross and with Escape', (tester) async {
    var closed = 0;
    await show(
      tester,
      Sheet(title: 'Settings', onClose: () => closed++, child: const Text('')),
    );
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(closed, 2);
  });
}
