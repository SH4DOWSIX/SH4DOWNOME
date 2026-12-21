import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../../shared/dial/dial.dart';
import '../../shared/notation/notation.dart';
import '../../shared/tempo_dial.dart';
import 'beat_info.dart';

/// The Beat Window as a dial, with the rhythm above it.
class DialStyle extends StatelessWidget {
  const DialStyle(this.section, {super.key});

  static const _notationHeight = 52.0;

  final Section section;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: StyleLayout.gap,
      children: [
        SizedBox(
          height: _notationHeight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Notation(section.notes, height: _notationHeight),
          ),
        ),
        TempoDial(section: section, size: DialSize.beatWindow),
        BeatInfo(section),
      ],
    );
  }
}
