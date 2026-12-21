import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../theme.dart';
import 'engraving.dart';
import 'glyph.dart';

/// The notes of one beat, written as music.
class Notation extends StatelessWidget {
  const Notation(this.notes, {required this.height, this.color, super.key});

  final List<Note> notes;
  final double height;

  /// The colour of the text around it, unless given.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final engraving = Engraving(notes);
    return CustomPaint(
      size: Size(engraving.width * height / Engraving.height, height),
      painter: _NotationPainter(
        EngravingInk(
          engraving,
          numberStyle: style
              .merge(AppText.strong)
              .copyWith(color: color, fontSize: numberSize),
        ),
      ),
    );
  }
}

class _NotationPainter extends CustomPainter {
  _NotationPainter(this.ink);

  final EngravingInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / Engraving.height);
    ink.paint(canvas);
  }

  @override
  bool shouldRepaint(_NotationPainter old) =>
      old.ink.engraving.notes != ink.engraving.notes ||
      old.ink.numberStyle != ink.numberStyle;
}

/// The size of a tuplet number, in the units of an [Engraving].
const numberSize = 10.0;

/// Draws an [Engraving] in its own units.
class EngravingInk {
  /// Notes are in the colour of [numberStyle], unless [colorOf] gives one for a note.
  EngravingInk(this.engraving, {required this.numberStyle, this.colorOf})
    : _ink = Paint()..color = numberStyle.color!;

  static const _dotRadius = 0.22 * Engraving.space;

  /// From the right edge of a head to the middle of its dot.
  static const _headToDot = 0.55 * Engraving.space;
  static const _restMiddle = 25.5;

  /// From the middle of a rest to its left side.
  static const _restHalfWidth = 5.0;
  static const _numberBaseline = 9.0;
  static const _bracketTop = 5.5;
  static const _bracketHook = 3.0;

  final Engraving engraving;
  final TextStyle numberStyle;
  final Paint _ink;

  final Color? Function(int note)? colorOf;

  void paint(Canvas canvas) {
    for (final (index, note) in engraving.notes.indexed) {
      final ink = _inkOf(index);
      if (note.stroke == Stroke.rest) {
        _rest(canvas, note, engraving.heads[index], ink);
      } else {
        _note(canvas, note, index, ink);
      }
    }
    for (final beam in engraving.beams) {
      canvas.drawRect(beam, _ink);
    }
    for (final number in engraving.numbers) {
      _number(canvas, number);
    }
  }

  void _note(Canvas canvas, Note note, int index, Paint ink) {
    final x = engraving.heads[index];
    final width = headWidth(note.value);
    final head = headOf(note.value);
    final left = x - width / 2 - head.path.getBounds().left * glyphScale;
    _glyph(canvas, head, Offset(left, Engraving.headY), ink);
    if (note.isDotted) {
      final dot = Offset(
        x + width / 2 + _headToDot,
        Engraving.headY - 0.35 * Engraving.space,
      );
      canvas.drawCircle(dot, _dotRadius, ink);
    }
    if (note.value == NoteValue.whole) return;
    final stem = engraving.stemX(index);
    final top = engraving.stemTopOf(index);
    canvas.drawRect(
      Rect.fromLTRB(
        stem,
        top,
        stem + Engraving.stemWidth,
        Engraving.stemBottom,
      ),
      ink,
    );
    final flag = _flagOf(note.value);
    if (flag != null && !engraving.isBeamed(index)) {
      _glyph(canvas, flag, Offset(stem + Engraving.stemWidth, top), ink);
    }
  }

  void _rest(Canvas canvas, Note note, double x, Paint ink) {
    final left = x - _restHalfWidth;
    final glyph = switch (note.value) {
      NoteValue.whole || NoteValue.half => null,
      NoteValue.quarter => Glyph.quarterRest,
      NoteValue.eighth => Glyph.eighthRest,
      NoteValue.sixteenth => Glyph.sixteenthRest,
      NoteValue.thirtySecond => Glyph.thirtySecondRest,
      NoteValue.sixtyFourth => Glyph.sixtyFourthRest,
    };
    if (glyph != null) {
      _glyph(canvas, glyph, Offset(left + 1, _restMiddle), ink);
    } else {
      // A whole rest hangs from a line, and a half rest lies on one.
      final top = note.value == NoteValue.whole ? _restMiddle : _restMiddle - 3;
      canvas
        ..drawRect(Rect.fromLTWH(left + 1, top, 8, 3), ink)
        ..drawRect(Rect.fromLTWH(left - 2, _restMiddle - .4, 14, .8), ink);
    }
    if (note.isDotted) {
      canvas.drawCircle(Offset(x + 6, _restMiddle - 2), _dotRadius, ink);
    }
  }

  void _glyph(Canvas canvas, Glyph glyph, Offset at, Paint ink) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(glyphScale, -glyphScale)
      ..drawPath(glyph.path, ink)
      ..restore();
  }

  void _number(Canvas canvas, TupletNumber number) {
    final text = TextPainter(
      text: TextSpan(text: '${number.number}', style: numberStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = text.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    text.paint(
      canvas,
      Offset(number.middle - text.width / 2, _numberBaseline - baseline),
    );
    if (!number.needsBracket) return;
    final gap = text.width / 2 + 2;
    final line = Paint()
      ..color = _ink.color
      ..style = PaintingStyle.stroke;
    void half(double outer, double inner) => canvas.drawPath(
      Path()
        ..moveTo(outer, _bracketTop + _bracketHook)
        ..lineTo(outer, _bracketTop)
        ..lineTo(inner, _bracketTop),
      line,
    );
    half(number.left - 4, number.middle - gap);
    half(number.right + 1, number.middle + gap);
  }

  static Glyph? _flagOf(NoteValue value) => switch (value) {
    NoteValue.whole || NoteValue.half || NoteValue.quarter => null,
    NoteValue.eighth => Glyph.eighthFlag,
    NoteValue.sixteenth => Glyph.sixteenthFlag,
    NoteValue.thirtySecond => Glyph.thirtySecondFlag,
    NoteValue.sixtyFourth => Glyph.sixtyFourthFlag,
  };

  Paint _inkOf(int note) => switch (colorOf?.call(note)) {
    final color? => Paint()..color = color,
    null => _ink,
  };
}
