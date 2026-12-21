import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_engine.dart';
import '../support/open_app.dart';

void main() {
  const longEnough = Duration(seconds: 1);

  Future<void> addSection(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Add section'));
    await tester.pump();
  }

  testWidgets('changes are saved together, shortly after the last', (
    tester,
  ) async {
    final store = FakeStore();
    await openApp(tester, FakeEngine(), store: store);
    await tester.pump(longEnough);
    expect(store.saved, isEmpty, reason: 'nothing has changed');

    await addSection(tester);
    await addSection(tester);
    await tester.pump(longEnough);
    expect(store.saved.single.piece.sections, hasLength(3));
  });

  testWidgets('closing the app saves the last change first', (tester) async {
    final store = FakeStore();
    final engine = FakeEngine();
    await openApp(tester, engine, store: store);
    await addSection(tester);
    final response = await WidgetsBinding.instance.handleRequestAppExit();
    expect(response, AppExitResponse.exit);
    expect(store.saved.single.piece.sections, hasLength(2));
    expect(engine.commands.last, 'close');
  });

  testWidgets('it says when saving fails, until it works again', (
    tester,
  ) async {
    final store = FakeStore()..isBroken = true;
    await openApp(tester, FakeEngine(), store: store);
    await addSection(tester);
    await tester.pump(longEnough);
    await tester.pump();
    final message = find.text('Your pieces could not be saved');
    expect(message, findsOneWidget);

    store.isBroken = false;
    await addSection(tester);
    await tester.pump(longEnough);
    await tester.pump();
    expect(message, findsNothing);
  });

  testWidgets('it says what could not be read', (tester) async {
    await openApp(tester, FakeEngine(), problem: 'Could not be read: Étude');
    expect(find.text('Could not be read: Étude'), findsOneWidget);
  });
}
