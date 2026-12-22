import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/shared/window_frame.dart';

void main() {
  /// A phone of 3.5 pixels to a point, with a camera strip of 141 pixels.
  Future<double> topOfScreen(WidgetTester tester, {double? clearance}) async {
    tester.view
      ..physicalSize = const Size(1272, 2772)
      ..devicePixelRatio = 3.5
      ..padding = const FakeViewPadding(top: 141);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WindowFrame(
        title: 'Test',
        topClearance: clearance,
        child: ListView(children: const [Text('First')]),
      ),
    );
    return tester.getTopLeft(find.text('First')).dy;
  }

  testWidgets('it keeps clear of the camera strip, as usual', (tester) async {
    expect(await topOfScreen(tester), 141 / 3.5);
  });

  testWidgets('given a clearance, only that is kept free at the top', (
    tester,
  ) async {
    expect(await topOfScreen(tester, clearance: 15), 15);
  });

  test('rounded corners are kept clear of where they curve at 45 degrees', () {
    // The OnePlus CPH2747's corners, 176 pixels at 3.5 pixels to a point.
    expect(clearOfCorners(176 / 3.5), closeTo(14.7, 0.1));
    expect(clearOfCorners(0), 0);
  });
}
