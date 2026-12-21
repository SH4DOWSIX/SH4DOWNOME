import 'package:flutter/widgets.dart';

import 'engine/rust_engine.dart';
import 'features/gallery/gallery_screen.dart';
import 'shared/window_frame.dart';

/// Where `cargo xtask gallery` starts. It shows the shared parts, each on its own. Not in the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final engine = await RustEngine.load();
  runApp(
    WindowFrame(
      title: 'SH4DOWNOME gallery',
      child: GalleryScreen(barOf: engine.barOf),
    ),
  );
}
