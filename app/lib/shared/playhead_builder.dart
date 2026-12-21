import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/beat_queue.dart';
import '../engine/engine.dart';
import 'playhead.dart';

/// Rebuilds at the moment each beat and note is heard. The playhead is null while stopped.
class PlayheadBuilder extends ConsumerStatefulWidget {
  const PlayheadBuilder({required this.builder, super.key});

  final Widget Function(BuildContext context, Playhead? playhead) builder;

  @override
  ConsumerState<PlayheadBuilder> createState() => _PlayheadBuilderState();
}

class _PlayheadBuilderState extends ConsumerState<PlayheadBuilder>
    with SingleTickerProviderStateMixin {
  static const _usPerMs = 1000;

  final _queue = BeatQueue();

  /// The section that is heard, and those that take over soon, by [Status.barId].
  final _sections = <int, (Section, Bar)>{};
  late final Engine _engine = ref.read(engineProvider);
  late final Ticker _everyFrame = createTicker((_) => _showNow());
  late final StreamSubscription<Beat> _beats;
  Playhead? _playhead;

  @override
  void initState() {
    super.initState();
    _beats = _engine.watchBeats().listen(_queue.add);
    ref
      ..listenManual(statusProvider, (_, status) {
        if (status.value case final status?) _remember(status);
      }, fireImmediately: true)
      ..listenManual(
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

  void _remember(Status status) {
    final section = status.section;
    if (section == null) return;
    // Accents change without another bar, so it may be here already.
    _sections[status.barId] = (section, _engine.barOf(section));
  }

  void _follow({required bool isPlaying}) {
    _queue.clear();
    if (isPlaying) {
      unawaited(_everyFrame.start());
    } else {
      _everyFrame.stop();
      if (_playhead != null) setState(() => _playhead = null);
    }
  }

  void _showNow() {
    // With Bluetooth, the sound is heard later than it leaves the computer.
    final delayMs = ref.read(statusProvider).value?.visualSyncMs ?? 0;
    final now = _engine.nowUs() - delayMs * _usPerMs;
    final heard = _queue.at(now);
    final playing = _sections[heard?.barId];
    if (heard == null || playing == null) return;
    // Sections before this one are never heard again.
    _sections.removeWhere((barId, _) => barId < heard.barId);

    final (section, bar) = playing;
    final playhead = Playhead.at(now, heard: heard, section: section, bar: bar);
    if (!playhead.looksLike(_playhead)) setState(() => _playhead = playhead);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _playhead);
}
