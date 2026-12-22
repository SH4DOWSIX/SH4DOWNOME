import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/tempo_marking.dart';
import '../engine/engine.dart';
import 'controls/number_field.dart';
import 'dial/dial.dart';
import 'playhead.dart';
import 'playhead_builder.dart';
import 'theme.dart';

/// The dial with the tempo in it. While playing, it shows the bar that is heard.
class TempoDial extends ConsumerWidget {
  const TempoDial({
    required this.section,
    required this.size,
    this.onTempoTyped,
    super.key,
  });

  /// Shown while stopped. While playing, it takes over at the next bar.
  final Section section;
  final DialSize size;

  /// Without it, the tempo is only shown.
  final ValueChanged<int>? onTempoTyped;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasTrainerTempo = ref.watch(
      statusProvider.select((status) => status.value?.hasTrainerTempo ?? false),
    );
    final stoppedBar = ref.read(engineProvider).barOf(section);
    return PlayheadBuilder(
      builder: (context, playhead) => Stack(
        alignment: Alignment.topCenter,
        children: [
          Dial(
            section: playhead?.section ?? section,
            bar: playhead?.bar ?? stoppedBar,
            size: size.size,
            beat: playhead?.beatOfBar ?? 0,
            note: playhead?.note ?? 0,
            isPlaying: playhead != null,
            isGraduated: true,
          ),
          Positioned(
            top: size.numberTop,
            child: _Tempo(
              bpm: tempoShown(
                section,
                playhead,
                hasTrainerTempo: hasTrainerTempo,
              ),
              size: size,
              onTyped: onTempoTyped,
            ),
          ),
        ],
      ),
    );
  }
}

/// The text keeps its size when the user asks for larger text, because it is large already and has
/// to fit into the dial.
class _Tempo extends StatelessWidget {
  const _Tempo({required this.bpm, required this.size, required this.onTyped});

  final int bpm;
  final DialSize size;
  final ValueChanged<int>? onTyped;

  @override
  Widget build(BuildContext context) {
    final onTyped = this.onTyped;
    return MediaQuery.withNoTextScaling(
      child: SizedBox(
        width: size.numberSize * 2,
        child: Column(
          children: [
            SizedBox(
              height: size.numberSize * DialSize.lineHeight,
              child: onTyped == null
                  ? Text(
                      '$bpm',
                      semanticsLabel: '$bpm beats per minute',
                      style: size.numberStyle,
                    )
                  : NumberField(
                      value: bpm,
                      min: Engine.slowestTempo,
                      max: Engine.fastestTempo,
                      label: 'Tempo',
                      style: size.numberStyle,
                      onChanged: onTyped,
                    ),
            ),
            const SizedBox(height: DialSize.markingGap),
            Text(
              tempoMarking(bpm),
              maxLines: 1,
              style: TextStyle(
                fontSize: size.markingSize,
                color: AppColors.quietText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
