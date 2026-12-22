import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../theme.dart';
import 'dial_marks.dart';

/// Draws the dial in the units of the designs, where it is 330 wide.
class DialPainter extends CustomPainter {
  const DialPainter({
    required this.marks,
    required this.beat,
    required this.note,
    required this.isPlaying,
    required this.isGraduated,
    required this.accentColor,
  });

  static const _drawnSize = 330.0;

  static const _emptyEdge = 14.0;
  static const _fullTurn = 2 * pi;

  static const _beatRadius = 144.0;
  static const _beatWidth = 10.0;
  static const _accentedBeatRadius = 141.0;
  static const _accentedBeatWidth = 16.0;
  static const _beatGap = 1.512 * pi / 180;
  static const _beatColor = Color(0xFF3A3F45);

  static const _tickRadius = 126.0;
  static const _restRadius = 119.0;
  static const _restColor = Color(0xFF767C84);
  static const _graduationLength = 3.0;

  /// Where pressing the dial means a tick, and from where on a beat.
  static const _insideTicks = 85.0;
  static const _betweenTicksAndBeats = 131.0;

  static const _pointerHalfWidth = 6.0;

  static const _mainPulseRadius = 5.5;
  static const _pulseLine = 2.0;

  final DialMarks marks;
  final int beat;
  final int note;
  final bool isPlaying;
  final bool isGraduated;
  final Color accentColor;

  _TickLook get _look => switch (marks) {
    DialMarks(section: Section(isCustom: false)) when isGraduated =>
      _TickLook.graduated,
    DialMarks(:final bar) when bar.notes.length > _TickLook.mostRoomy =>
      _TickLook.dense,
    _ => _TickLook.roomy,
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(_scale(size));
    _drawBeats(canvas);
    if (marks.isPolyrhythm) {
      _drawPulses(canvas);
      return;
    }
    if (isGraduated) _drawGraduations(canvas);
    _drawTicks(canvas);
  }

  /// The beat whose part of the ring is at this place, if any.
  int? beatAt(Offset place, Size size) {
    final (radius, turn) = _locate(place, size);
    if (radius < _betweenTicksAndBeats) return null;
    return marks.beatAt(turn * marks.bar.length);
  }

  /// The note whose tick is nearest to this place, if it is among the ticks.
  int? noteAt(Offset place, Size size) {
    final (radius, turn) = _locate(place, size);
    if (radius < _insideTicks || radius >= _betweenTicksAndBeats) return null;
    double distance(int note) {
      final apart = (marks.turnAt(marks.bar.notes[note].position) - turn).abs();
      return min(apart, 1 - apart);
    }

    return Iterable<int>.generate(marks.bar.notes.length)
        .reduce((a, b) => distance(b) < distance(a) ? b : a);
  }

  /// How far from the middle a place is, and how far around.
  (double, double) _locate(Offset place, Size size) {
    final fromMiddle = (place - size.center(Offset.zero)) / _scale(size);
    final turn = atan2(fromMiddle.dx, -fromMiddle.dy) / _fullTurn;
    return (fromMiddle.distance, turn % 1);
  }

  /// Dials without graduations are drawn up to the edge.
  double _scale(Size size) =>
      size.width / (_drawnSize - 2 * (isGraduated ? 0 : _emptyEdge));

  void _drawBeats(Canvas canvas) {
    for (var index = 0; index < marks.beats; index++) {
      final start = marks.beatStart(index) * _fullTurn;
      final end = marks.beatStart(index + 1) * _fullTurn;
      final gap = min(_beatGap, (end - start) / 4);
      final isAccented = marks.isBeatAccented(index);
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset.zero,
          radius: isAccented ? _accentedBeatRadius : _beatRadius,
        ),
        start + gap - pi / 2,
        end - start - 2 * gap,
        false,
        Paint()
          ..color = index == beat ? accentColor : _beatColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = isAccented ? _accentedBeatWidth : _beatWidth,
      );
    }
  }

  void _drawGraduations(Canvas canvas) {
    final paint = Paint()
      ..color = AppColors.outline
      ..strokeWidth = 1;
    for (final turn in marks.graduations) {
      _at(canvas, turn, () => _tick(canvas, _graduationLength, paint));
    }
  }

  void _drawTicks(Canvas canvas) {
    final look = _look;
    for (final (index, tick) in marks.bar.notes.indexed) {
      final isNow = index == note;
      final isAccent = marks.section.isCustom && tick.stroke == Stroke.accent;
      _at(canvas, marks.turnAt(tick.position), () {
        if (tick.stroke == Stroke.rest) {
          canvas.drawCircle(
            const Offset(0, -_restRadius),
            look.restSize,
            Paint()
              ..color = isNow ? AppColors.white : _restColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
          );
          return;
        }
        final isOnBeat = marks.isOnBeat(tick);
        final (length, width, color) = isAccent
            ? (_TickLook.accentLength, look.accentWidth, _TickLook.accentColor)
            : isOnBeat
            ? (_TickLook.beatLength, look.beatWidth, look.color)
            : (look.length, look.width, look.color);
        _tick(
          canvas,
          length,
          Paint()
            ..color = isNow ? AppColors.white : color
            ..strokeWidth = width,
        );
      });
    }
    final now = marks.bar.notes.elementAtOrNull(note);
    if (now != null) _drawPointer(canvas, marks.turnAt(now.position), look);
  }

  void _drawPointer(Canvas canvas, double turn, _TickLook look) {
    // It stays clear of the longest tick.
    final hasAccents =
        marks.section.isCustom &&
        marks.bar.notes.any((note) => note.stroke == Stroke.accent);
    final tip = hasAccents ? _TickLook.pointerBelowAccents : look.pointerRadius;
    _at(
      canvas,
      turn,
      () => canvas.drawPath(
        Path()
          ..moveTo(0, -tip)
          ..lineTo(-_pointerHalfWidth, -tip + look.pointerHeight)
          ..lineTo(_pointerHalfWidth, -tip + look.pointerHeight)
          ..close(),
        Paint()..color = accentColor,
      ),
    );
  }

  void _drawPulses(Canvas canvas) {
    final radius = isGraduated ? 112.0 : 114.0;
    final ring = isGraduated ? 8.0 : 8.5;
    void draw(double position, double size, Paint paint) => _at(
      canvas,
      marks.turnAt(position),
      () => canvas.drawCircle(Offset(0, -radius), size, paint),
    );

    // While playing, only the clicks heard last stand out, as in the Classic style.
    final heardMain = isPlaying
        ? marks.heardPulse(marks.bar.mainPulses, note)
        : null;
    final heardSecondary = isPlaying
        ? marks.heardPulse(marks.bar.secondaryPulses, note)
        : null;
    final (main, mainHeard) = isPlaying
        ? (AppColors.grid, accentColor)
        : (AppColors.light, AppColors.light);
    final (secondary, secondaryHeard) = isPlaying
        ? (AppColors.grid, AppColors.white)
        : (accentColor, accentColor);
    for (final (index, position) in marks.bar.mainPulses.indexed) {
      draw(
        position,
        _mainPulseRadius,
        Paint()..color = index == heardMain ? mainHeard : main,
      );
    }
    for (final (index, position) in marks.bar.secondaryPulses.indexed) {
      draw(
        position,
        ring,
        Paint()
          ..color = index == heardSecondary ? secondaryHeard : secondary
          ..style = PaintingStyle.stroke
          ..strokeWidth = _pulseLine,
      );
    }
  }

  /// Draws as if at the top of the dial, turned to its place.
  void _at(Canvas canvas, double turn, VoidCallback draw) {
    canvas
      ..save()
      ..rotate(turn * _fullTurn);
    draw();
    canvas.restore();
  }

  void _tick(Canvas canvas, double length, Paint paint) => canvas.drawLine(
    const Offset(0, -_tickRadius),
    Offset(0, -_tickRadius + length),
    paint,
  );

  @override
  bool shouldRepaint(DialPainter old) =>
      old.marks.section != marks.section ||
      old.marks.bar != marks.bar ||
      old.beat != beat ||
      old.note != note ||
      old.isPlaying != isPlaying ||
      old.isGraduated != isGraduated ||
      old.accentColor != accentColor;
}

/// The sizes of ticks. The designs have one set for dials with graduations, and two for the others.
enum _TickLook {
  graduated(
    length: 10,
    width: 2,
    beatWidth: 3,
    accentWidth: 3.8,
    restSize: 3,
    color: Color(0xFF767C84),
    pointerRadius: 107,
    pointerHeight: 12,
  ),
  roomy(
    length: 11,
    width: 2.4,
    beatWidth: 2.4,
    accentWidth: 3.8,
    restSize: 3,
    color: Color(0xFF8B9199),
    pointerRadius: 103,
    pointerHeight: 11,
  ),
  dense(
    length: 11,
    width: 1.6,
    beatWidth: 1.6,
    accentWidth: 3,
    restSize: 1.8,
    color: Color(0xFF8B9199),
    pointerRadius: 103,
    pointerHeight: 11,
  );

  const _TickLook({
    required this.length,
    required this.width,
    required this.beatWidth,
    required this.accentWidth,
    required this.restSize,
    required this.color,
    required this.pointerRadius,
    required this.pointerHeight,
  });

  /// With more notes than this, everything is thinner.
  static const mostRoomy = 32;
  static const beatLength = 18.0;
  static const accentLength = 26.0;
  static const accentColor = Color(0xFFC9CCD0);
  static const pointerBelowAccents = 93.0;

  final double length;
  final double width;
  final double beatWidth;
  final double accentWidth;
  final double restSize;
  final Color color;

  /// How far the tip of the pointer is from the middle.
  final double pointerRadius;
  final double pointerHeight;
}
