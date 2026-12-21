import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'engine/engine.dart';
import 'features/player/player_screen.dart';
import 'shared/window_frame.dart';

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
    _lifecycle = AppLifecycleListener(onExitRequested: _fadeOutAndExit);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<AppExitResponse> _fadeOutAndExit() async {
    await ref.read(engineProvider).close();
    return AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) {
    return const WindowFrame(title: 'SH4DOWNOME', child: PlayerScreen());
  }
}
