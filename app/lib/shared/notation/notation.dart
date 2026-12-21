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
        engraving,
        style.merge(AppText.strong).copyWith(color: color, fontSize: 10),
      ),
    );
  }
}

class _NotationPainter extends CustomPainter {
  _NotationPainter(this.engraving, this.numberStyle)
    : _ink = Paint()..color = numberStyle.color!;

  static const _headSize = Size(10, 7.4);
  static const _headTurn = -20 * 3.14159265 / 180;
  static const _stemBottom = 33.0;
  static const _dotRadius = 1.4;
  static const _headScale = 0.029;
  static const _flagScale = 0.024;
  static const _restScale = 0.024;
  static const _restMiddle = 25.5;
  static const _numberBaseline = 9.0;
  static const _bracketTop = 5.5;
  static const _bracketHook = 3.0;

  final Engraving engraving;
  final TextStyle numberStyle;
  final Paint _ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / Engraving.height);
    for (final (index, note) in engraving.notes.indexed) {
      if (note.stroke == Stroke.rest) {
        _rest(canvas, note, engraving.headX(index));
      } else {
        _note(canvas, note, index);
      }
    }
    for (final beam in engraving.beams) {
      canvas.drawRect(beam, _ink);
    }
    for (final number in engraving.numbers) {
      _number(canvas, number);
    }
  }

  void _note(Canvas canvas, Note note, int index) {
    final x = engraving.headX(index);
    _head(canvas, note.value, x);
    if (note.isDotted) {
      canvas.drawCircle(Offset(x + 9, Engraving.headY - 1.5), _dotRadius, _ink);
    }
    if (note.value == NoteValue.whole) return;
    final stem = engraving.stemX(index);
    canvas.drawRect(
      Rect.fromLTRB(
        stem,
        Engraving.stemTop,
        stem + Engraving.stemWidth,
        _stemBottom,
      ),
      _ink,
    );
    final flag = _flagOf(note.value);
    if (flag != null && !engraving.isBeamed(index)) {
      final top = Offset(stem + Engraving.stemWidth, Engraving.stemTop);
      _glyph(canvas, flag, top, _flagScale);
    }
  }

  void _head(Canvas canvas, NoteValue value, double x) {
    final glyph = switch (value) {
      NoteValue.whole => Glyph.wholeHead,
      NoteValue.half => Glyph.halfHead,
      _ => null,
    };
    if (glyph != null) {
      final left = Offset(x - _headSize.width / 2, Engraving.headY);
      _glyph(canvas, glyph, left, _headScale);
      return;
    }
    canvas
      ..save()
      ..translate(x, Engraving.headY)
      ..rotate(_headTurn)
      ..drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: _headSize.width,
          height: _headSize.height,
        ),
        _ink,
      )
      ..restore();
  }

  void _rest(Canvas canvas, Note note, double x) {
    final left = x - _headSize.width / 2;
    final glyph = switch (note.value) {
      NoteValue.whole || NoteValue.half => null,
      NoteValue.quarter => Glyph.quarterRest,
      NoteValue.eighth => Glyph.eighthRest,
      NoteValue.sixteenth => Glyph.sixteenthRest,
      NoteValue.thirtySecond => Glyph.thirtySecondRest,
      NoteValue.sixtyFourth => Glyph.sixtyFourthRest,
    };
    if (glyph != null) {
      _glyph(canvas, glyph, Offset(left + 1, _restMiddle), _restScale);
    } else {
      // A whole rest hangs from a line, and a half rest lies on one.
      final top = note.value == NoteValue.whole ? _restMiddle : _restMiddle - 3;
      canvas
        ..drawRect(Rect.fromLTWH(left + 1, top, 8, 3), _ink)
        ..drawRect(Rect.fromLTWH(left - 2, _restMiddle - .4, 14, .8), _ink);
    }
    if (note.isDotted) {
      canvas.drawCircle(Offset(x + 6, _restMiddle - 2), _dotRadius, _ink);
    }
  }

  void _glyph(Canvas canvas, Glyph glyph, Offset at, double scale) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale, -scale)
      ..drawPath(glyph.path, _ink)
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

  @override
  bool shouldRepaint(_NotationPainter old) =>
      old.engraving.notes != engraving.notes || old.numberStyle != numberStyle;
}
