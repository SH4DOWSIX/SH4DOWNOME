import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/app_folder.dart';
import 'data/library_editor.dart';
import 'data/library_store.dart';
import 'data/settings_editor.dart';
import 'data/settings_store.dart';
import 'engine/engine.dart';
import 'engine/rust_engine.dart';
import 'shared/window_frame.dart';

Future<void> main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) {
    // The whole screen, without the status and navigation bars. A swipe from the edge shows them.
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  final engine = await RustEngine.load();
  final folder = AppFolder.ofUser(arguments);
  final pieces = LibraryFolder(folder);
  final loaded = await pieces.load(engine);
  final settingsFolder = SettingsFolder(folder);
  final settings = await settingsFolder.load();
  engine
    ..open(
      section: loaded.library.piece.section,
      sound: settings.settings.sound,
      volumePercent: settings.settings.volumePercent,
    )
    ..keepBeatWindowOnTop(settings.settings.isBeatWindowOnTop);
  runApp(
    ProviderScope(
      overrides: [
        engineProvider.overrideWithValue(engine),
        libraryStoreProvider.overrideWithValue(pieces),
        loadedLibraryProvider.overrideWithValue(loaded),
        settingsStoreProvider.overrideWithValue(settingsFolder),
        loadedSettingsProvider.overrideWithValue(settings),
        if (Platform.isAndroid) ...[
          topClearanceProvider.overrideWithValue(
            clearOfCorners(double.parse(arguments[1])),
          ),
          hasOwnWindowsProvider.overrideWithValue(false),
        ],
      ],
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
