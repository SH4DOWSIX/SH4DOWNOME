import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../shared/theme.dart';

/// One bar for each section of a range, as tall as its tempo, with the chosen section first.
class TempoBars extends StatelessWidget {
  const TempoBars({required this.tempos, super.key});

  /// In BPM, the chosen section first.
  final List<int> tempos;

  @override
  Widget build(BuildContext context) {
    final isFalling = tempos.length > 1 && tempos.last < tempos.first;
    final count = tempos.length;
    return Semantics(
      image: true,
      label: count == 1
          ? 'Only the chosen section, at ${tempos.first} BPM'
          : '$count sections ${isFalling ? 'falling' : 'rising'} '
                'from ${tempos.first} to ${tempos.last} BPM',
      child: CustomPaint(
        size: Size.infinite,
        painter: _BarsPainter(
          tempos,
          MediaQuery.textScalerOf(context),
          Accent.of(context),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.tempos, this.textScaler, this.accent);

  /// Up to 100 BPM, bars grow by this share of the height for each BPM, as in the design.
  static const _heightPerBpm = 0.01;
  static const _widestGap = 4.0;

  /// Below this share of the width, bars are too thin for the widest gap.
  static const _narrowestWithWideGap = 12.0;

  /// Below this, bars touch.
  static const _narrowestWithGap = 3.0;
  static const _labelGap = 6.0;

  /// Kept clear between two numbers.
  static const _labelSpace = 6.0;

  final List<int> tempos;
  final TextScaler textScaler;
  final Color accent;

  TextPainter _label(int bpm) => TextPainter(
    text: TextSpan(text: '$bpm', style: AppText.normal.copyWith(fontSize: 14)),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final count = tempos.length;
    final share = size.width / count;
    final gap = share >= _narrowestWithWideGap
        ? _widestGap
        : share >= _narrowestWithGap
        ? 1.0
        : 0.0;
    final barWidth = (size.width - gap * (count - 1)) / count;
    final slot = barWidth + gap;

    final fastest = tempos.reduce(math.max);
    final widest = _label(fastest);
    final labelHeight = widest.height;
    final widestLabel = widest.width;
    widest.dispose();
    final roomForBars = size.height - labelHeight - _labelGap;
    final perBpm = math.min(size.height * _heightPerBpm, roomForBars / fastest);

    // Numbers that would touch are left out, at an even spacing.
    final labelEvery = ((widestLabel + _labelSpace) / slot).ceil();

    var labelsEnd = double.negativeInfinity;
    for (final (place, bpm) in tempos.indexed) {
      final left = place * slot;
      final height = bpm * perBpm;
      canvas.drawRect(
        Rect.fromLTWH(left, roomForBars - height, barWidth, height),
        Paint()..color = place == 0 ? accent : AppColors.outline,
      );
      if (place % labelEvery != 0) continue;
      final label = _label(bpm);
      // Kept inside, so the first and last can be pushed towards their neighbours.
      final x = (left + (barWidth - label.width) / 2).clamp(
        0.0,
        size.width - label.width,
      );
      if (x >= labelsEnd + _labelSpace) {
        label.paint(canvas, Offset(x, roomForBars + _labelGap));
        labelsEnd = x + label.width;
      }
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.textScaler != textScaler ||
      old.accent != accent ||
      !listEquals(old.tempos, tempos);
}
