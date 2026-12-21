import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/features/gallery/gallery_screen.dart';
import 'package:sh4downome/shared/window_frame.dart';

import '../support/real_engine.dart';

/// Every shared part, compared with a saved image. After a wanted change, look at the new image
/// that `flutter test --update-goldens` makes.
void main() {
  testWidgets('the shared parts look as before', (tester) async {
    final engine = (await tester.runAsync(loadRealEngine))!;
    tester.view
      ..physicalSize = const Size(1280, 2300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WindowFrame(
        title: 'Gallery',
        child: GalleryScreen(barOf: engine.barOf),
      ),
    );
    await expectLater(
      find.byType(WindowFrame),
      matchesGoldenFile('../images/gallery.png'),
    );
  });
}
