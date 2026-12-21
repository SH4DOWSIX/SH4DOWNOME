import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/engine.dart';
import '../../shared/dial/dial.dart';
import '../../shared/notation/notation.dart';
import '../../shared/playhead_builder.dart';
import '../../shared/tempo_dial.dart';
import '../../shared/time_left.dart';

/// The Beat Window as a dial, with the rhythm above it.
class DialStyle extends StatelessWidget {
  const DialStyle(this.section, {super.key});

  static const _gap = 36.0;
  static const _notationHeight = 52.0;

  final Section section;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: _gap,
      children: [
        SizedBox(
          height: _notationHeight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Notation(section.notes, height: _notationHeight),
          ),
        ),
        TempoDial(section: section, size: DialSize.beatWindow),
        _Info(section),
      ],
    );
  }
}

/// The time signature, and while playing, how far the speed trainer and the timer are.
class _Info extends ConsumerWidget {
  const _Info(this.section);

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
