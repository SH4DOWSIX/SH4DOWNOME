import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/features/pieces/piece_row.dart';
import 'package:sh4downome/features/player/section_row.dart';
import 'package:sh4downome/shared/dial/dial.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';

void main() {
  /// Not until everything rests, because the dial never does while playing.
  Future<void> press(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump();
    }
  }

  Future<void> pressText(WidgetTester tester, String text) =>
      press(tester, find.text(text));

  Future<FakeEngine> open(
    WidgetTester tester, {
    Size size = narrowWindow,
    FakeEngine? engine,
    FakeStore? store,
  }) async {
    final used = engine ?? FakeEngine();
    await openApp(
      tester,
      used,
      size: size,
      library: designLibrary,
      store: store,
    );
    await tester.pumpAndSettle();
    return used;
  }

  Future<void> openPieces(WidgetTester tester) =>
      press(tester, find.bySemanticsLabel(RegExp('^Piece: ')));

  Future<void> openActions(WidgetTester tester, String name) =>
      press(tester, find.bySemanticsLabel('Rename or delete $name'));

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(EditableText).last, text);
    await tester.pumpAndSettle();
  }

  List<String> listed(WidgetTester tester) => [
    for (final row in tester.widgetList<PieceRow>(find.byType(PieceRow)))
      row.name,
  ];

  testWidgets('a pressed piece opens and plays', (tester) async {
    final engine = await open(tester);
    await openPieces(tester);
    await pressText(tester, 'Andantino');
    expect(find.byType(PieceRow), findsNothing);
    expect(find.text('Andantino'), findsOneWidget);
    expect(engine.commands, ['section Andantino 1']);
  });

  testWidgets('the open piece only closes the list', (tester) async {
    final engine = await open(tester);
    await openPieces(tester);
    await pressText(tester, '16th 4/4');
    expect(find.byType(PieceRow), findsNothing);
    expect(engine.commands, isEmpty);
  });

  testWidgets('the search shows what fits, or says that nothing does', (
    tester,
  ) async {
    await open(tester);
    await openPieces(tester);
    await type(tester, 'ancora');
    expect(listed(tester), ['Ancora 4/4', 'Ancora 6/8']);
    await type(tester, 'waltz');
    expect(find.text('No pieces found'), findsOneWidget);
    await type(tester, '');
    expect(listed(tester), hasLength(9));
  });

  testWidgets('a new piece opens, and is saved', (tester) async {
    final store = FakeStore();
    final engine = await open(tester, store: store);
    await press(tester, find.bySemanticsLabel('New piece'));
    await type(tester, '  Nocturne ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Nocturne'), findsOneWidget);
    expect(engine.commands, ['section Section 1']);
    expect(store.saved.last.piece.name, 'Nocturne');
    expect(store.saved.last.pieces, hasLength(10));
  });

  testWidgets('a new piece from the list closes the list', (tester) async {
    await open(tester);
    await openPieces(tester);
    await pressText(tester, 'New piece');
    await type(tester, 'Nocturne');
    await pressText(tester, 'Create');
    expect(find.text('Nocturne'), findsOneWidget);
    expect(find.text('Sections'), findsOneWidget);
  });

  testWidgets('a taken name is refused, and a free one offered', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, find.bySemanticsLabel('New piece'));
    await type(tester, 'Andantino');
    await pressText(tester, 'Create');
    const refusal = 'There is already a piece with this name.';
    expect(find.text(refusal), findsOneWidget);
    expect(engine.commands, isEmpty);

    await type(tester, 'Andantino!');
    expect(find.text(refusal), findsNothing);

    await type(tester, 'Andantino');
    await pressText(tester, 'Create');
    await pressText(tester, 'Use “Andantino 2”');
    expect(find.text(refusal), findsNothing);
    await pressText(tester, 'Create');
    expect(find.text('Andantino 2'), findsOneWidget);
    expect(find.text('Create'), findsNothing);
  });

  testWidgets('nothing is made without a name, or after Escape', (
    tester,
  ) async {
    final engine = await open(tester);
    await press(tester, find.bySemanticsLabel('New piece'));
    await type(tester, '   ');
    await pressText(tester, 'Create');
    expect(find.text('Create'), findsOneWidget);
    await type(tester, 'Nocturne');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Create'), findsNothing);
    expect(find.text('16th 4/4'), findsOneWidget);
    expect(engine.commands, isEmpty);
  });

  testWidgets('a piece is renamed below its dots', (tester) async {
    final engine = await open(tester);
    await openPieces(tester);
    await openActions(tester, 'Andantino');
    await pressText(tester, 'Rename');
    // Its own name is not taken.
    await press(tester, find.text('Rename').last);
    expect(find.text('Cancel'), findsNothing);

    await openActions(tester, 'Andantino');
    await pressText(tester, 'Rename');
    await type(tester, 'Berceuse');
    await press(tester, find.text('Rename').last);
    expect(listed(tester), contains('Berceuse'));
    expect(listed(tester), isNot(contains('Andantino')));
    expect(engine.commands, isEmpty, reason: 'the same piece goes on');
  });

  testWidgets('the dots hide Rename and Delete again', (tester) async {
    await open(tester);
    await openPieces(tester);
    await openActions(tester, 'Andantino');
    expect(find.text('Delete'), findsOneWidget);
    await openActions(tester, 'Andantino');
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('a piece is only deleted after the question', (tester) async {
    final engine = await open(tester);
    await openPieces(tester);
    await openActions(tester, 'Andantino');
    await pressText(tester, 'Delete');
    expect(find.text('Delete “Andantino”?'), findsOneWidget);
    expect(find.textContaining('Its 11 sections'), findsOneWidget);
    await pressText(tester, 'Cancel');
    expect(listed(tester), contains('Andantino'));

    await pressText(tester, 'Delete');
    await press(tester, find.text('Delete').last);
    expect(listed(tester), isNot(contains('Andantino')));
    expect(engine.commands, isEmpty, reason: 'another piece is open');

    await openActions(tester, '16th 4/4');
    await pressText(tester, 'Delete');
    await press(tester, find.text('Delete').last);
    expect(engine.commands, ['section 4th 4/4 1']);
  });

  testWidgets('Rename and Delete of the last piece in sight are in sight', (
    tester,
  ) async {
    await open(tester, size: const Size(390, 440));
    await openPieces(tester);
    final last = listed(tester).lastWhere(
      (name) => find
          .bySemanticsLabel('Rename or delete $name')
          .hitTestable()
          .evaluate()
          .isNotEmpty,
    );
    await openActions(tester, last);
    expect(find.text('Delete').hitTestable(), findsOneWidget);
  });

  testWidgets('while the speed trainer runs, the piece stays open', (
    tester,
  ) async {
    final engine = await open(tester);
    await pressText(tester, 'Speed');
    await pressText(tester, 'Start');
    engine.commands.clear();
    await press(tester, find.bySemanticsLabel('New piece'));
    await openPieces(tester);
    await pressText(tester, 'Andantino');
    await pressText(tester, 'New piece');
    await openActions(tester, '16th 4/4');
    await pressText(tester, 'Delete');
    expect(find.text('Cancel'), findsNothing);
    expect(find.byType(PieceRow), findsWidgets);
    expect(engine.commands, isEmpty);
  });

  testWidgets('in a wide window, the dial and Start stay beside the list', (
    tester,
  ) async {
    final engine = await open(tester, size: wideWindow);
    await openPieces(tester);
    expect(find.text('Sections'), findsNothing);
    expect(find.byType(Dial), findsOneWidget);
    await pressText(tester, 'Start');
    expect(engine.commands, ['start']);

    await pressText(tester, 'Stop');
    await type(tester, 'ancora');
    tester.view.physicalSize = narrowWindow;
    await tester.pumpAndSettle();
    expect(listed(tester), hasLength(2), reason: 'the search is kept');
    expect(find.byType(Dial), findsNothing);
    await press(tester, find.bySemanticsLabel('Close'));
    expect(find.text('Sections'), findsOneWidget);
  });

  Future<void> hold(WidgetTester tester, String text) async {
    await tester.longPress(find.text(text));
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump();
    }
  }

  testWidgets('holding a section renames it, and pressing it again does not', (
    tester,
  ) async {
    final engine = await open(tester);
    await pressText(tester, 'Section 2');
    await pressText(tester, 'Section 2');
    expect(find.text('Rename section'), findsNothing);
    await hold(tester, 'Section 2');
    expect(find.text('Rename section'), findsOneWidget);
    // Sections may have the same name.
    await type(tester, 'Section 1');
    await pressText(tester, 'Rename');
    expect(
      find.descendant(
        of: find.byType(SectionRow),
        matching: find.text('Section 1'),
      ),
      findsNWidgets(2),
    );
    expect(engine.commands, ['section Section 2', 'section Section 1']);
  });

  testWidgets('holding a section that is not chosen chooses and renames it', (
    tester,
  ) async {
    final engine = await open(tester);
    await hold(tester, 'Section 2');
    expect(find.text('Rename section'), findsOneWidget);
    expect(engine.commands, ['section Section 2']);
  });

  testWidgets('a right click renames a section', (tester) async {
    await open(tester);
    await tester.tap(find.text('Section 2'), buttons: kSecondaryButton);
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump();
    }
    expect(find.text('Rename section'), findsOneWidget);
  });

  testWidgets('the chosen section and the open piece are scrolled to', (
    tester,
  ) async {
    const low = Size(390, 520);
    await open(tester, size: low);
    await openPieces(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    await pressText(tester, 'Arpeggios Practice Quarter Notes');
    expect(find.text('Last one').hitTestable(), findsOneWidget);
    await openPieces(tester);
    expect(
      find.text('Arpeggios Practice Quarter Notes').hitTestable(),
      findsOneWidget,
    );
  });
}
