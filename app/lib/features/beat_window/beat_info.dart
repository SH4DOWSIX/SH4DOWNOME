import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/engine.dart';
import '../../shared/playhead_builder.dart';
import '../../shared/theme.dart';
import '../../shared/time_left.dart';

/// How every style but the Dial is laid out: its picture, the tempo, and [BeatInfo].
class StyleLayout extends StatelessWidget {
  const StyleLayout({
    required this.section,
    required this.picture,
    this.bpm,
    super.key,
  });

  static const gap = 36.0;
  static const sides = 16.0;
  static const _tempoSize = 32.0;

  final Section section;
  final Widget picture;

  /// Without it, the picture shows the tempo itself.
  final int? bpm;

  @override
  Widget build(BuildContext context) {
    final bpm = this.bpm;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: sides),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: gap,
        children: [
          picture,
          if (bpm != null)
            Text(
              '$bpm BPM',
              semanticsLabel: '$bpm beats per minute',
              style: AppText.strong.copyWith(fontSize: _tempoSize, height: 1),
            ),
          BeatInfo(section),
        ],
      ),
    );
  }
}

/// The time signature, and while playing, how far the speed trainer and the timer are.
class BeatInfo extends ConsumerWidget {
  const BeatInfo(this.section, {super.key});

  static const _gap = 36.0;

  final Section section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final barsPerStep = ref.watch(
      statusProvider.select(
        (status) => status.value?.practice.speedTrainer?.barsPerStep,
      ),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontSize: 19),
        child: PlayheadBuilder(
          builder: (_, playhead) => TimeLeftBuilder(
            builder: (_, secondsLeft) {
              final beat = playhead?.beat;
              final hasBar =
                  barsPerStep != null && beat != null && !beat.isCountIn;
              return Row(
                mainAxisSize: MainAxisSize.min,
                spacing: _gap,
                children: [
                  Text('${section.timeTop}/${section.timeBottom}'),
                  if (hasBar)
                    Text('Bar ${beat.bar % barsPerStep + 1} of $barsPerStep'),
                  if (secondsLeft != null)
                    Text('${minutesAndSeconds(secondsLeft)} left'),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Goes from 1 to 0 in [duration] after each beat, and stays at 1 while stopped. What it holds
/// stays as it is.
class BeatFlash extends StatefulWidget {
  const BeatFlash({
    required this.beatKey,
    required this.duration,
    required this.builder,
    super.key,
  });

  /// Changes with every beat. Null while stopped.
  final Object? beatKey;
  final Duration duration;
  final Widget Function(BuildContext context, double strength) builder;

  @override
  State<BeatFlash> createState() => _BeatFlashState();
}

class _BeatFlashState extends State<BeatFlash>
    with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    if (widget.beatKey != null) _fade.forward(from: 0);
  }

  @override
  void didUpdateWidget(BeatFlash old) {
    super.didUpdateWidget(old);
    if (widget.beatKey != old.beatKey && widget.beatKey != null) {
      _fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _fade,
    builder: (context, _) => widget.builder(
      context,
      widget.beatKey == null
          ? 1
          : 1 - Curves.easeOutCubic.transform(_fade.value),
    ),
  );
}
