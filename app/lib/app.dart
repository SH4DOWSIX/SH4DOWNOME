import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/background_play.dart';
import 'data/library_editor.dart';
import 'data/settings_editor.dart';
import 'data/updates.dart';
import 'engine/engine.dart';
import 'features/beat_window/beat_window_screen.dart';
import 'features/beat_window/follow_main_window.dart';
import 'features/pattern_editor/pattern_editor_screen.dart';
import 'features/pieces/new_piece.dart';
import 'features/pieces/pieces_screen.dart';
import 'features/player/player_screen.dart';
import 'features/practice/practice_screen.dart';
import 'features/rhythm/rhythm_screen.dart';
import 'features/section_range/section_range_screen.dart';
import 'features/settings/settings_screen.dart';
import 'shared/controls/sheet.dart';
import 'shared/keyboard_shortcuts.dart';
import 'shared/theme.dart';
import 'shared/window_frame.dart';

class BeatWindow extends ConsumerWidget {
  const BeatWindow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accentRgb = ref.watch(
      statusProvider.select((status) => status.value?.accentRgb),
    );
    return WindowFrame(
      topClearance: ref.watch(topClearanceProvider),
      title: 'SH4DOWNOME Beat Window',
      background: AppColors.beatWindow,
      accent: accentRgb == null ? AppColors.accent : Color(_opaque | accentRgb),
      child: const FollowMainWindow(child: BeatWindowScreen()),
    );
  }

  static const _opaque = 0xFF000000;
}

class MainWindow extends ConsumerStatefulWidget {
  const MainWindow({super.key});

  @override
  ConsumerState<MainWindow> createState() => _MainWindowState();
}

class _MainWindowState extends ConsumerState<MainWindow> {
  late final AppLifecycleListener _lifecycle;
  Timer? _updateCheck;

  /// As in the Qt app, so that starting up comes first.
  static const _updateCheckDelay = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    // Every change is saved while this window is there.
    ref
      ..listenManual(librarySaverProvider, (_, _) {})
      ..listenManual(settingsSaverProvider, (_, _) {})
      // So that playback goes on with the screen off.
      ..listenManual(playingNamesProvider, (_, names) {
        final background = ref.read(backgroundPlayProvider);
        switch (names) {
          case (:final piece, :final section):
            background.play(piece: piece, section: section);
          case null:
            background.end();
        }
      })
      // The Beat Window in its own window draws the beat in the same way.
      ..listenManual(
        settingsProvider.select(
          (s) => (s.accent, s.visualSyncMs, s.style, s.polyrhythmStyle),
        ),
        (_, look) => ref
            .read(engineProvider)
            .changeLook(
              accentRgb: look.$1.toARGB32() & _rgb,
              visualSyncMs: look.$2,
              style: look.$3,
              polyrhythmStyle: look.$4,
            ),
        fireImmediately: true,
      );
    if (ref.read(hasSystemBarsProvider)) {
      ref.listenManual(
        settingsProvider.select((s) => s.isFullScreen),
        (_, isFullScreen) => unawaited(_showSystemBars(!isFullScreen)),
        fireImmediately: true,
      );
    }
    _lifecycle = AppLifecycleListener(onExitRequested: _fadeOutAndExit);
    if (ref.read(checksForUpdatesAtStartProvider)) {
      _updateCheck = Timer(
        _updateCheckDelay,
        () => unawaited(
          ref.read(updatesProvider.notifier).check(isAtStart: true),
        ),
      );
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _updateCheck?.cancel();
    super.dispose();
  }

  Future<AppExitResponse> _fadeOutAndExit() async {
    await ref.read(librarySaverProvider).finish();
    await ref.read(settingsSaverProvider).finish();
    await ref.read(engineProvider).close();
    return AppExitResponse.exit;
  }

  static const _rgb = 0xFFFFFF;

  /// Without them, a swipe from the edge shows them for a moment. With them, their icons are light
  /// on the dark app, whatever the phone's own theme.
  static Future<void> _showSystemBars(bool isShown) async {
    if (!isShown) {
      return SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0x00000000),
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0x00000000),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFullScreen = ref.watch(
      settingsProvider.select((s) => s.isFullScreen),
    );
    return WindowFrame(
      // With the bars shown, the top is kept free below the status bar.
      topClearance: isFullScreen ? ref.watch(topClearanceProvider) : null,
      title: 'SH4DOWNOME',
      accent: ref.watch(settingsProvider.select((s) => s.accent)),
      child: const _MainScreens(),
    );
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

  /// Opens over Rhythm, which stays as it was underneath, so that its X still puts everything back.
  Widget? _patternEditor;

  /// Keeps a sheet as it is when the window becomes wide or narrow, where it has another place.
  final _sheetKey = GlobalKey();

  /// Given back to Rhythm when the pattern editor closes, so that its keys work again.
  final _sheetFocus = FocusScopeNode();

  @override
  void dispose() {
    _sheetFocus.dispose();
    super.dispose();
  }

  void _open(Widget sheet) =>
      setState(() => _sheet = KeyedSubtree(key: _sheetKey, child: sheet));

  void _close() => setState(() {
    _sheet = null;
    _patternEditor = null;
  });

  void _openRhythm(RhythmTab tab) => _open(
    RhythmScreen(
      tab: tab,
      onClose: _close,
      onOpenPatternEditor: _openPatternEditor,
    ),
  );

  void _openPatternEditor(int? index) => setState(
    () => _patternEditor = PatternEditorScreen(
      // Each opening starts afresh.
      key: UniqueKey(),
      index: index,
      onClose: _closePatternEditor,
    ),
  );

  void _closePatternEditor() {
    setState(() => _patternEditor = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sheetFocus.requestFocus();
    });
  }

  Widget? get _shownSheet {
    final sheet = _sheet;
    if (sheet == null) return null;
    final editor = _patternEditor;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: editor != null,
          child: ExcludeFocus(
            excluding: editor != null,
            child: CoveredSheet(
              isCovered: editor != null,
              child: FocusScope(node: _sheetFocus, child: sheet),
            ),
          ),
        ),
        ?editor,
      ],
    );
  }

  /// The Beat Window inside the app, while it is open.
  Route<void>? _beatWindow;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      statusProvider.select((status) => status.value?.isPlaying ?? false),
      (_, isPlaying) => _followPlayback(isPlaying: isPlaying),
    );
  }

  void _followPlayback({required bool isPlaying}) {
    if (!ref.read(settingsProvider).opensBeatWindow) return;
    isPlaying ? _openBeatWindow() : _closeBeatWindow();
  }

  void _openBeatWindow() {
    if (_beatWindow != null) return;
    final navigator = Navigator.of(context);
    final route = PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => KeyboardShortcuts(
        hasSections: false,
        child: BeatWindowScreen(onClose: navigator.pop),
      ),
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
    _beatWindow = route;
    unawaited(
      navigator.push(route).whenComplete(() {
        if (_beatWindow == route) _beatWindow = null;
      }),
    );
  }

  void _closeBeatWindow() {
    final route = _beatWindow;
    if (route == null) return;
    _beatWindow = null;
    Navigator.of(context).removeRoute(route);
  }

  @override
  Widget build(BuildContext context) {
    final sheet = _shownSheet;
    return KeyboardShortcuts(hasSections: sheet == null, child: _player(sheet));
  }

  Widget _player(Widget? sheet) {
    return PlayerScreen(
      sheet: sheet,
      onPiecesPressed: () => _open(PiecesScreen(onClose: _close)),
      onNewPiecePressed: () => unawaited(makeNewPiece(context, ref)),
      onSettingsPressed: () => _open(SettingsScreen(onClose: _close)),
      onTimePressed: () => _openRhythm(RhythmTab.time),
      onSubdivisionPressed: () => _openRhythm(RhythmTab.subdivision),
      onPolyrhythmPressed: () => _openRhythm(RhythmTab.polyrhythm),
      onAddRangePressed: () => _open(SectionRangeScreen(onClose: _close)),
      onPracticePressed: () => _open(PracticeScreen(onClose: _close)),
      onBeatWindowPressed: _openBeatWindow,
    );
  }
}
