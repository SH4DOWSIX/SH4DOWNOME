import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/engine.dart';

/// Keeps the Beat Window on top when the main window wants that, and closes it when the main window
/// asks for it or is gone.
class FollowMainWindow extends ConsumerStatefulWidget {
  const FollowMainWindow({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<FollowMainWindow> createState() => _FollowMainWindowState();
}

class _FollowMainWindowState extends ConsumerState<FollowMainWindow> {
  /// The other side is `windows/runner/beat_window.cpp`.
  static const _window = MethodChannel('sh4downome/beat_window');

  late final StreamSubscription<bool> _isOnTop;

  /// Closed by hand, the window still hears from the main window until this program ends. Ending
  /// the news first means nothing is sent to it after it is gone.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onExitRequested: _endNewsAndExit);
    _isOnTop = ref
        .read(engineProvider)
        .watchStatus()
        .map((status) => status.isBeatWindowOnTop)
        .distinct()
        .listen(
          (isOnTop) => _window.invokeMethod<void>('setAlwaysOnTop', isOnTop),
          onDone: () => _window.invokeMethod<void>('close'),
        );
  }

  Future<AppExitResponse> _endNewsAndExit() async {
    await ref.read(engineProvider).close();
    return AppExitResponse.exit;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_isOnTop.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
