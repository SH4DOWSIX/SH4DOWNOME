import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/engine.dart';
import '../../shared/beat_row.dart';
import '../../shared/flat_button.dart';
import '../../shared/theme.dart';

/// Start, Stop and tempo. The approved main screen replaces this in phase 4.
class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key});

  static const _buttonHeight = 68.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(statusProvider).value;
    final section = status?.section;
    if (status == null || section == null) return const SizedBox.shrink();
    final engine = ref.read(engineProvider);
    final message = status.message;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _Tempo(bpm: section.bpm)),
        _BeatWindowButtons(
          isOpen: status.isBeatWindowOpen,
          isOnTop: status.isBeatWindowOnTop,
        ),
        BeatRow(beatsPerBar: section.timeTop),
        if (message != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.quietText),
              ),
            ),
          ),
        SizedBox(
          height: _buttonHeight,
          child: FlatButton(
            label: status.isPlaying ? 'Stop' : 'Start',
            color: AppColors.startButton,
            onPressed: status.isPlaying
                ? engine.stop
                : () => engine.start(const Practice(hasCountIn: false)),
          ),
        ),
      ],
    );
  }
}

class _BeatWindowButtons extends ConsumerWidget {
  const _BeatWindowButtons({required this.isOpen, required this.isOnTop});

  static const _height = 48.0;

  final bool isOpen;
  final bool isOnTop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.read(engineProvider);
    return SizedBox(
      height: _height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FlatButton(
              label: isOpen ? 'Close Beat Window' : 'Open Beat Window',
              onPressed: isOpen
                  ? engine.closeBeatWindow
                  : engine.openBeatWindow,
            ),
          ),
          Expanded(
            child: FlatButton(
              label: 'On top: ${isOnTop ? 'on' : 'off'}',
              semanticLabel: 'Keep the Beat Window on top',
              isOn: isOnTop,
              onPressed: () => engine.keepBeatWindowOnTop(!isOnTop),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tempo extends ConsumerWidget {
  const _Tempo({required this.bpm});

  static const _steps = [-10, -1, 1, 10];
  static const _stepButtonSize = Size(72, 48);

  final int bpm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$bpm',
              semanticsLabel: '$bpm beats per minute',
              style: const TextStyle(fontSize: 120, height: 1.1),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final step in _steps)
              SizedBox.fromSize(
                size: _stepButtonSize,
                child: FlatButton(
                  label: step < 0 ? '−${-step}' : '+$step',
                  semanticLabel: step < 0
                      ? 'Slower by ${-step}'
                      : 'Faster by $step',
                  onPressed: () => ref
                      .read(engineProvider)
                      .changeTempo(
                        (bpm + step).clamp(
                          Engine.slowestTempo,
                          Engine.fastestTempo,
                        ),
                      ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
