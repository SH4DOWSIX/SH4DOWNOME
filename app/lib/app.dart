import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/library_editor.dart';
import 'engine/engine.dart';
import 'features/beat_window/beat_window_screen.dart';
import 'features/beat_window/follow_main_window.dart';
import 'features/player/player_screen.dart';
import 'features/settings/settings_screen.dart';
import 'shared/theme.dart';
import 'shared/window_frame.dart';

class BeatWindow extends StatelessWidget {
  const BeatWindow({super.key});

  @override
  Widget build(BuildContext context) {
    return const WindowFrame(
      title: 'SH4DOWNOME Beat Window',
      background: AppColors.beatWindow,
      child: FollowMainWindow(child: BeatWindowScreen()),
    );
  }
}

class MainWindow extends ConsumerStatefulWidget {
  const MainWindow({super.key});

  @override
  ConsumerState<MainWindow> createState() => _MainWindowState();
}

class _MainWindowState extends ConsumerState<MainWindow> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Every change is saved while this window is there.
    ref.listenManual(librarySaverProvider, (_, _) {});
    _lifecycle = AppLifecycleListener(onExitRequested: _fadeOutAndExit);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<AppExitResponse> _fadeOutAndExit() async {
    await ref.read(librarySaverProvider).finish();
    await ref.read(engineProvider).close();
    return AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) {
    return const WindowFrame(title: 'SH4DOWNOME', child: _MainScreens());
  }
}

/// The main screen, and the screens that open over it.
class _MainScreens extends StatelessWidget {
  const _MainScreens();

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    void open(Widget screen) => unawaited(
      navigator.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => screen,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      ),
    );
    return PlayerScreen(
      onSettingsPressed: () => open(SettingsScreen(onClose: navigator.pop)),
      onBeatWindowPressed: () => open(BeatWindowScreen(onClose: navigator.pop)),
    );
  }
}
