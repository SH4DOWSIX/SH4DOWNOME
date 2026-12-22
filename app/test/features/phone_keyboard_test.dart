import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';
import '../support/real_engine.dart';

/// The phone's keyboard comes up over the bottom of the screen. What is typed must stay in sight
/// above it, upright and on its side.
void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  /// The owner's phone, and about the height of its keyboard, in points.
  final phones = <String, (Size, double)>{
    'upright': (Size(phoneOnItsSide.height, phoneOnItsSide.width), 340),
    'on its side': (phoneOnItsSide, 220),
  };

  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.ensureVisible(find.bySemanticsLabel(label).last);
    await tester.tap(find.bySemanticsLabel(label).last);
    await tester.pumpAndSettle();
  }

  /// Types in each place that takes typing on the screen, with the keyboard up.
  Future<void> typeEverywhere(
    WidgetTester tester,
    Size screen,
    double keyboard,
  ) async {
    final places = find.bySemanticsLabel(RegExp(r', type a value$'));
    final count = places.evaluate().length;
    final texts = find.byType(EditableText).evaluate().length;
    expect(count + texts, isNonZero, reason: 'something to type in');
    for (var place = 0; place < count + texts; place++) {
      if (place < count) {
        final number = places.at(place);
        await tester.ensureVisible(number);
        await tester.tap(number);
      } else {
        final text = find.byType(EditableText).at(place - count);
        await tester.ensureVisible(text);
        await tester.tap(text);
      }
      await tester.pump();
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();

      final typing = find.byWidgetPredicate(
        (widget) => widget is EditableText && widget.focusNode.hasFocus,
      );
      expect(typing, findsOneWidget);
      final where = tester.getRect(typing);
      expect(where.top, greaterThanOrEqualTo(0), reason: 'place $place');
      expect(
        where.bottom,
        lessThanOrEqualTo(screen.height - keyboard),
        reason: 'place $place is under the keyboard',
      );
      expect(tester.takeException(), isNull);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      FocusManager.instance.primaryFocus?.unfocus();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
    }
  }

  final screens = <String, List<Pattern>>{
    'the main screen': [],
    'Pieces': [RegExp('^Piece: ')],
    'Time': [RegExp('^Time: ')],
    'Polyrhythm': [RegExp('^Time: '), 'Polyrhythm'],
    'Timer and speed': [RegExp('^Timer: ')],
    'Add section range': ['Add section range'],
    'Accent colour': ['Settings', 'Accent: custom colour'],
  };
  for (final MapEntry(key: phone, value: (screen, keyboard))
      in phones.entries) {
    for (final MapEntry(key: name, value: presses) in screens.entries) {
      testWidgets('$phone, what is typed in $name stays in sight', (
        tester,
      ) async {
        await openApp(
          tester,
          FakeEngine(
            status: statusWith(section: designPiece.section),
            music: music,
          ),
          size: screen,
          piece: designPiece,
          hasOwnWindows: false,
        );
        for (final label in presses) {
          await press(tester, label);
        }
        await typeEverywhere(tester, screen, keyboard);
      });
    }

    testWidgets('$phone, a name is typed above the keyboard', (tester) async {
      await openApp(tester, FakeEngine(), size: screen, piece: designPiece);
      await press(tester, 'New piece');
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final shown in [
        find.byType(EditableText),
        find.text('Cancel').last,
      ]) {
        expect(
          tester.getRect(shown).bottom,
          lessThanOrEqualTo(screen.height - keyboard),
        );
      }
      tester.view.resetViewInsets();
    });
  }
}
