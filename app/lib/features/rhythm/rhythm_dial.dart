import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../engine/engine.dart';
import '../../shared/dial/dial.dart';
import '../../shared/playhead.dart';
import '../../shared/playhead_builder.dart';

/// The dial of the chosen section, with what is being changed in its middle.
///
/// It shows a change straight away. The main dial waits until it is heard.
class RhythmDial extends ConsumerWidget {
  const RhythmDial({
    required this.size,
    required this.child,
    this.onBeatPressed,
    this.onNotePressed,
    super.key,
  });

  /// What fits between the ticks, as a share of the size.
  static const _middle = .64;

  final double size;
  final Widget child;
  final ValueChanged<int>? onBeatPressed;
  final ValueChanged<int>? onNotePressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(pieceProvider.select((piece) => piece.section));
    final bar = ref.read(engineProvider).barOf(section);
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          PlayheadBuilder(
            builder: (_, playhead) {
              final heard = _isLike(playhead, bar) ? playhead : null;
              return Dial(
                section: section,
                bar: bar,
                size: size,
                beat: heard?.beatOfBar ?? 0,
                note: heard?.note ?? 0,
                isPlaying: heard != null,
                onBeatPressed: onBeatPressed,
                onNotePressed: onNotePressed,
              );
            },
          ),
          IgnorePointer(
            child: MediaQuery.withNoTextScaling(
              child: SizedBox(
                width: size * _middle,
                child: FittedBox(fit: BoxFit.scaleDown, child: child),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Whether the bar that is heard has its beats and notes in the same places.
  static bool _isLike(Playhead? playhead, Bar bar) =>
      playhead != null &&
      playhead.bar.length == bar.length &&
      playhead.bar.notes.length == bar.notes.length;
}

/// Large text for the middle of a [RhythmDial].
class DialText extends StatelessWidget {
  const DialText(this.text, {required this.size, super.key});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: size,
      height: DialSize.lineHeight,
      fontWeight: FontWeight.w500,
      letterSpacing: size * -.02,
    ),
  );
}
