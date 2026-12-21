import 'dart:math';

import 'heard.dart';

/// One turn of a polyrhythm: the bar, or a beat if it fits into every beat.
class PolyrhythmCycle {
  PolyrhythmCycle(Heard heard) {
    final bar = heard.bar;
    final ratio = heard.section.polyrhythm;
    final perBeat = ratio?.isPerBeat ?? false;
    length = perBeat ? 1 : bar.length;
    main = [
      for (final position in bar.mainPulses)
        if (position < length - _same) position,
    ];
    secondary = [
      for (final position in bar.secondaryPulses)
        if (position < length - _same) position,
    ];
    final now = heard.notePosition;
    if (now == null) return;
    final inCycle = now % length;
    heardAt = inCycle / length;
    heardMain = _lastAt(main, inCycle);
    heardSecondary = _lastAt(secondary, inCycle);
  }

  static const _same = 1e-6;

  late final double length;
  late final List<double> main;
  late final List<double> secondary;

  /// The clicks that were heard last, or null while stopped.
  int? heardMain;
  int? heardSecondary;

  /// Clicks in the row that has more of them.
  int get most => max(1, max(main.length, secondary.length));

  /// Where the clicks that were heard last are, from 0 to 1. Null while stopped.
  double? heardAt;

  static int? _lastAt(List<double> pulses, double position) {
    final index = pulses.lastIndexWhere((pulse) => pulse <= position + _same);
    return index < 0 ? null : index;
  }
}
