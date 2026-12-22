import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../theme.dart';
import 'dial_marks.dart';
import 'dial_painter.dart';

/// A bar as a dial. One bar is one turn, and every note is at its true time.
class Dial extends StatelessWidget {
  const Dial({
    required this.section,
    required this.bar,
    required this.size,
    this.beat = 0,
    this.note = 0,
    this.isPlaying = false,
    this.isGraduated = false,
    this.accentColor,
    this.onBeatPressed,
    this.onNotePressed,
    super.key,
  });

  final Section section;

  /// The bar of [section], from the engine.
  final Bar bar;

  /// Its width and height.
  final double size;

  /// The part of the outer ring that is lit.
  final int beat;

  /// The note that is lit.
  final int note;

  /// Whether [note] is being heard. A polyrhythm then lights the clicks heard last, as Classic does.
  final bool isPlaying;

  /// Whether there are fine marks between the notes, as on the main screen and in the Beat Window.
  final bool isGraduated;

  /// The user's accent colour, unless given.
  final Color? accentColor;

  /// Given a part of the outer ring. It only works with a mouse or finger, so there have to be
  /// buttons that do the same.
  final ValueChanged<int>? onBeatPressed;

  /// Given a note of the bar. As with [onBeatPressed], there have to be buttons too.
  final ValueChanged<int>? onNotePressed;

  @override
  Widget build(BuildContext context) {
    final painter = DialPainter(
      marks: DialMarks(section, bar),
      beat: beat,
      note: note,
      isPlaying: isPlaying,
      isGraduated: isGraduated,
      accentColor: accentColor ?? Accent.of(context),
    );
    final canBePressed = onBeatPressed != null || onNotePressed != null;
    return Semantics(
      image: true,
      label: 'Bar dial',
      child: GestureDetector(
        excludeFromSemantics: true,
        onTapUp: canBePressed
            ? (tap) => _press(painter, tap.localPosition)
            : null,
        child: RepaintBoundary(
          child: CustomPaint(size: Size.square(size), painter: painter),
        ),
      ),
    );
  }

  void _press(DialPainter painter, Offset place) {
    final beat = painter.beatAt(place, Size.square(size));
    final note = painter.noteAt(place, Size.square(size));
    if (beat != null) onBeatPressed?.call(beat);
    if (note != null) onNotePressed?.call(note);
  }
}

/// How the tempo is written inside a dial of a certain size, as in the designs.
enum DialSize {
  main(size: 330, numberTop: 104, numberSize: 104, markingSize: 17),
  wide(size: 470, numberTop: 158, numberSize: 150, markingSize: 21),
  beatWindow(size: 380, numberTop: 122, numberSize: 132, markingSize: 18);

  const DialSize({
    required this.size,
    required this.numberTop,
    required this.numberSize,
    required this.markingSize,
  });

  final double size;
  final double numberTop;
  final double numberSize;
  final double markingSize;

  static const markingGap = 8.0;
  static const lineHeight = .9;

  TextStyle get numberStyle => TextStyle(
    fontSize: numberSize,
    height: lineHeight,
    fontWeight: FontWeight.w500,
    letterSpacing: numberSize * -.02,
  );
}
