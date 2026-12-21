import 'package:flutter/widgets.dart';

import 'beat_builder.dart';
import 'theme.dart';

/// One block for each beat of the bar, lit while that beat is heard. The dial replaces this in
/// phase 4.
///
/// Only for quarter notes, where every note is a beat.
class BeatRow extends StatelessWidget {
  const BeatRow({required this.beatsPerBar, this.height = 24, super.key});

  final int beatsPerBar;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: BeatBuilder(
          builder: (context, beat) => Row(
            children: [
              for (var place = 0; place < beatsPerBar; place++)
                Expanded(
                  child: Container(
                    height: height,
                    margin: const EdgeInsets.all(4),
                    color: place == beat?.note
                        ? AppColors.accent
                        : AppColors.lines,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
