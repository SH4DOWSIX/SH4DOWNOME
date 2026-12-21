import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/engine.dart';
import '../../shared/dial/dial_marks.dart';
import '../../shared/playhead.dart';
import '../../shared/playhead_builder.dart';

/// What a style draws: the bar that is heard, or while stopped, that of the chosen section.
class Heard {
  Heard({
    required this.section,
    required this.bar,
    required this.playhead,
    required this.bpm,
  });

  final Section section;
  final Bar bar;

  /// Null while stopped.
  final Playhead? playhead;

  /// The tempo to show.
  final int bpm;

  late final marks = DialMarks(section, bar);

  bool get isPlaying => playhead != null;

  /// The beat that is heard, from 0. The first while stopped.
  int get beat => playhead?.beatOfBar ?? 0;

  /// The note of [bar] that is heard. Null while stopped.
  int? get note => playhead?.note;

  /// Where [note] starts in the bar. Null while stopped.
  double? get notePosition =>
      playhead == null ? null : bar.notes[playhead!.note].position;

  /// Changes with every beat, so that a style can flash on it.
  Object? get beatKey => switch (playhead) {
    null => null,
    final playhead => (
      playhead.beat.barId,
      playhead.beat.isCountIn,
      playhead.beat.bar,
      playhead.beatOfBar,
    ),
  };
}

/// Rebuilds at the moment each note is heard.
class HeardBuilder extends ConsumerWidget {
  const HeardBuilder({required this.section, required this.builder, super.key});

  /// Shown while stopped. While playing, it takes over at the next bar.
  final Section section;
  final Widget Function(BuildContext context, Heard heard) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasTrainerTempo = ref.watch(
      statusProvider.select((status) => status.value?.hasTrainerTempo ?? false),
    );
    final stoppedBar = ref.read(engineProvider).barOf(section);
    return PlayheadBuilder(
      builder: (context, playhead) => builder(
        context,
        Heard(
          section: playhead?.section ?? section,
          bar: playhead?.bar ?? stoppedBar,
          playhead: playhead,
          bpm: tempoShown(section, playhead, hasTrainerTempo: hasTrainerTempo),
        ),
      ),
    );
  }
}
