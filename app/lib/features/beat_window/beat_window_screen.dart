import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/engine.dart';
import '../../shared/beat_row.dart';

/// The tempo and the beat. The approved styles replace this in phases 4 and 5.
class BeatWindowScreen extends ConsumerWidget {
  const BeatWindowScreen({super.key});

  static const _beatHeight = 160.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(statusProvider).value;
    // Until the main window has said something, there is nothing to show.
    if (status == null || status.bpm == 0) return const SizedBox.shrink();
    return Column(
      children: [
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${status.bpm}',
                semanticsLabel: '${status.bpm} beats per minute',
                style: const TextStyle(fontSize: 160, height: 1.1),
              ),
            ),
          ),
        ),
        BeatRow(beatsPerBar: status.beatsPerBar, height: _beatHeight),
      ],
    );
  }
}
