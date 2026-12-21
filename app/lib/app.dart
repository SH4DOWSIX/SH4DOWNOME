import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/library_editor.dart';
import 'engine/engine.dart';
import 'features/beat_window/beat_window_screen.dart';
import 'features/beat_window/follow_main_window.dart';
import 'features/pieces/new_piece.dart';
import 'features/pieces/pieces_screen.dart';
import 'features/player/player_screen.dart';
import 'features/rhythm/rhythm_screen.dart';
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
class _MainScreens extends ConsumerStatefulWidget {
  const _MainScreens();

  @override
  ConsumerState<_MainScreens> createState() => _MainScreensState();
}

class _MainScreensState extends ConsumerState<_MainScreens> {
  Widget? _sheet;

  /// Keeps a sheet as it is when the window becomes wide or narrow, where it has another place.
  final _sheetKey = GlobalKey();

  void _open(Widget sheet) =>
      setState(() => _sheet = KeyedSubtree(key: _sheetKey, child: sheet));

  void _close() => setState(() => _sheet = null);

  void _openRhythm(RhythmTab tab) =>
      _open(RhythmScreen(tab: tab, onClose: _close));

  void _openBeatWindow() {
    final navigator = Navigator.of(context);
    unawaited(
      navigator.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => BeatWindowScreen(onClose: navigator.pop),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PlayerScreen(
      sheet: _sheet,
      onPiecesPressed: () => _open(PiecesScreen(onClose: _close)),
      onNewPiecePressed: () => unawaited(makeNewPiece(context, ref)),
      onSettingsPressed: () => _open(SettingsScreen(onClose: _close)),
      onTimePressed: () => _openRhythm(RhythmTab.time),
      onSubdivisionPressed: () => _openRhythm(RhythmTab.subdivision),
      onBeatWindowPressed: _openBeatWindow,
    );
  }
}
