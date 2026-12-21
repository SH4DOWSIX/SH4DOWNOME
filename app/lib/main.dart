import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'engine/engine.dart';
import 'engine/rust_engine.dart';

const _firstTempo = 120;
const _beatsPerBar = 4;
const _volumePercent = 50;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final engine = await RustEngine.load();
  engine.open(
    bpm: _firstTempo,
    beatsPerBar: _beatsPerBar,
    volumePercent: _volumePercent,
  );
  runApp(
    ProviderScope(
      overrides: [engineProvider.overrideWithValue(engine)],
      child: const MainWindow(),
    ),
  );
}

/// Where the Beat Window starts. It is a program of its own, and only hears from the main window.
@pragma('vm:entry-point')
Future<void> beatWindowMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final engine = await RustEngine.load();
  engine.followMainWindow();
  runApp(
    ProviderScope(
      overrides: [engineProvider.overrideWithValue(engine)],
      child: const BeatWindow(),
    ),
  );
}
