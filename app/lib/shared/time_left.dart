import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';

/// Rebuilds for every second that the practice timer goes down. Null when it is not running.
class TimeLeftBuilder extends ConsumerStatefulWidget {
  const TimeLeftBuilder({required this.builder, super.key});

  final Widget Function(BuildContext context, int? secondsLeft) builder;

  @override
  ConsumerState<TimeLeftBuilder> createState() => _TimeLeftBuilderState();
}

/// When the timer started, on the engine's clock, and for how long.
typedef _Run = ({int startUs, int seconds});

class _TimeLeftBuilderState extends ConsumerState<TimeLeftBuilder>
    with SingleTickerProviderStateMixin {
  late final Ticker _everyFrame = createTicker((_) => _showNow());
  _Run? _run;
  int? _secondsLeft;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      statusProvider.select((status) => _runOf(status.value)),
      (_, run) => _follow(run),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _everyFrame.dispose();
    super.dispose();
  }

  static _Run? _runOf(Status? status) {
    final seconds = status?.practice.timerSeconds;
    final start = status?.startedAtUs;
    if (seconds == null || start == null) return null;
    return (startUs: start, seconds: seconds);
  }

  void _follow(_Run? run) {
    _run = run;
    if (run == null) {
      _everyFrame.stop();
      if (_secondsLeft != null) setState(() => _secondsLeft = null);
    } else if (!_everyFrame.isActive) {
      unawaited(_everyFrame.start());
    }
  }

  void _showNow() {
    final (:startUs, :seconds) = _run!;
    final played = ref.read(engineProvider).nowUs() - startUs;
    // The first click may still have to be heard.
    final left = (seconds - played / Duration.microsecondsPerSecond)
        .ceil()
        .clamp(0, seconds);
    if (left != _secondsLeft) setState(() => _secondsLeft = left);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _secondsLeft);
}

/// As on a clock: 5:00.
String minutesAndSeconds(int seconds) =>
    '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';
