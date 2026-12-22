import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/beat_note.dart';
import '../data/tempo_marking.dart';
import '../engine/engine.dart';
import 'controls/number_field.dart';
import 'dial/dial.dart';
import 'notation/notation.dart';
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
    final engine = ref.read(engineProvider);
    final stoppedBar = engine.barOf(section);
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
              beat: _beatOf(engine, playhead?.section ?? section),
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
  const _Tempo({
    required this.bpm,
    required this.beat,
    required this.size,
    required this.onTyped,
  });

  final int bpm;

  /// The note the tempo counts, such as a dotted quarter in 6/8.
  final Note beat;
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
                      semanticsLabel: '$bpm ${_namesOf(beat)} per minute',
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
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: size.markingSize * .3,
              children: [
                // As a score writes it: the note that counts, then the speed
                Semantics(
                  label: 'Counting ${_namesOf(beat)}',
                  excludeSemantics: true,
                  child: Transform.translate(
                    offset: Offset(0, size.markingSize * _noteDrop),
                    child: Notation(
                      [beat],
                      height: size.markingSize * _noteHeight,
                      color: AppColors.quietText,
                    ),
                  ),
                ),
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
          ],
        ),
      ),
    );
  }
}

/// The note is drawn this many times the height of the marking's text, and lowered this much,
/// so that its head sits on the line of the text.
const _noteHeight = 2.0;
const _noteDrop = -0.2;

/// Such as "dotted quarter notes" or "half notes".
String _namesOf(Note note) {
  final value = switch (note.value) {
    NoteValue.whole => 'whole',
    NoteValue.half => 'half',
    NoteValue.quarter => 'quarter',
    NoteValue.eighth => 'eighth',
    NoteValue.sixteenth => '16th',
    NoteValue.thirtySecond => '32nd',
    NoteValue.sixtyFourth => '64th',
  };
  return '${note.isDotted ? 'dotted ' : ''}$value notes';
}

Note _beatOf(Engine engine, Section section) =>
    beatNoteOf(engine, section.timeTop, section.timeBottom);
