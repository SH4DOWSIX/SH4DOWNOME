import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/beat_queue.dart';
import '../engine/engine.dart';

/// Rebuilds at the moment each beat is heard. The beat is null while stopped.
class BeatBuilder extends ConsumerStatefulWidget {
  const BeatBuilder({required this.builder, super.key});

  final Widget Function(BuildContext context, Beat? beat) builder;

  @override
  ConsumerState<BeatBuilder> createState() => _BeatBuilderState();
}

class _BeatBuilderState extends ConsumerState<BeatBuilder>
    with SingleTickerProviderStateMixin {
  final _queue = BeatQueue();
  late final Ticker _everyFrame = createTicker((_) => _showCurrentBeat());
  late final StreamSubscription<Beat> _beats;
  Beat? _beat;

  @override
  void initState() {
    super.initState();
    _beats = ref.read(engineProvider).watchBeats().listen(_queue.add);
    ref.listenManual(
      statusProvider.select((status) => status.value?.isPlaying ?? false),
      (_, isPlaying) => _follow(isPlaying: isPlaying),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    unawaited(_beats.cancel());
    _everyFrame.dispose();
    super.dispose();
  }

  void _follow({required bool isPlaying}) {
    _queue.clear();
    if (isPlaying) {
      unawaited(_everyFrame.start());
    } else {
      _everyFrame.stop();
      if (_beat != null) setState(() => _beat = null);
    }
  }

  void _showCurrentBeat() {
    final beat = _queue.at(ref.read(engineProvider).nowUs());
    if (beat != _beat) setState(() => _beat = beat);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _beat);
}
