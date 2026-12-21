import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../../shared/theme.dart';
import 'beat_info.dart';
import 'heard.dart';
import 'polyrhythm_cycle.dart';

/// A circle for every beat, with a dot for each of its notes. A polyrhythm has a row of filled
/// circles for its main clicks, and one of rings for the others, each where it is heard.
class ClassicStyle extends StatelessWidget {
  const ClassicStyle(this.section, {super.key});

  final Section section;

  @override
  Widget build(BuildContext context) {
    final accent = Accent.of(context);
    return HeardBuilder(
      section: section,
      builder: (context, heard) => StyleLayout(
        section: section,
        bpm: heard.bpm,
        picture: LayoutBuilder(
          builder: (context, room) {
            final painter = heard.marks.isPolyrhythm
                ? _PolyrhythmPainter(
                    heard,
                    accent: accent,
                    width: room.maxWidth,
                  )
                : _BeatsPainter(heard, accent: accent, width: room.maxWidth);
            return CustomPaint(
              size: Size(room.maxWidth, painter.height),
              painter: painter,
            );
          },
        ),
      ),
    );
  }
}

abstract class _ClassicPainter extends CustomPainter {
  _ClassicPainter(this.heard, {required this.accent, required this.width});

  static const gap = 11.0;

  final Heard heard;
  final Color accent;
  final double width;

  double get height;

  @override
  bool shouldRepaint(_ClassicPainter old) =>
      !identical(old.heard.bar, heard.bar) ||
      old.heard.note != heard.note ||
      old.heard.beat != heard.beat ||
      old.accent != accent ||
      old.width != width;
}

class _BeatsPainter extends _ClassicPainter {
  _BeatsPainter(super.heard, {required super.accent, required super.width});

  static const _largest = 80.0;
  static const _mostRows = 4;
  static const _mostInRow = 4;

  /// As in the design: a dot 6 wide, 21 from the middle of a circle 58 wide.
  static const _dotSize = 6 / 58;
  static const _dotDistance = 21 / 29;
  static const _restLine = 1.5;

  late final int _beats = heard.marks.beats;
  late final int _rows = min(_mostRows, (_beats / _mostInRow).ceil());
  late final int _inRow = (_beats / _rows).ceil();
  late final double _size = min(
    _largest,
    (width - _ClassicPainter.gap * (_inRow - 1)) / _inRow,
  );

  @override
  double get height => _rows * _size + (_rows - 1) * _ClassicPainter.gap;

  @override
  void paint(Canvas canvas, Size size) {
    for (var beat = 0; beat < _beats; beat++) {
      final row = beat ~/ _inRow;
      final inThisRow = min(_inRow, _beats - row * _inRow);
      final rowWidth =
          inThisRow * _size + (inThisRow - 1) * _ClassicPainter.gap;
      final left =
          (size.width - rowWidth) / 2 +
          (beat % _inRow) * (_size + _ClassicPainter.gap);
      final top = row * (_size + _ClassicPainter.gap);
      _beat(canvas, beat, Offset(left + _size / 2, top + _size / 2));
    }
  }

  void _beat(Canvas canvas, int beat, Offset middle) {
    final isHeard = heard.isPlaying && beat == heard.beat;
    canvas.drawCircle(
      middle,
      _size / 2,
      Paint()..color = isHeard ? accent : AppColors.grid,
    );
    final notes = [
      for (final (index, note) in heard.bar.notes.indexed)
        if (heard.marks.beatAt(note.position) == beat) (index, note),
    ];
    final distance = _size / 2 * _dotDistance;
    // Many notes in one beat have smaller dots, so that they stay apart.
    final radius = min(
      _size * _dotSize / 2,
      pi * distance / max(1, notes.length) * .35,
    );
    for (final (index, note) in notes) {
      final angle = (note.position - beat) * 2 * pi - pi / 2;
      final place = middle + Offset.fromDirection(angle, distance);
      final paint = Paint()
        ..color = index == heard.note ? AppColors.white : AppColors.background;
      if (note.stroke == Stroke.rest) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = _restLine;
        canvas.drawCircle(place, radius - _restLine / 2, paint);
      } else {
        canvas.drawCircle(place, radius, paint);
      }
    }
  }
}

class _PolyrhythmPainter extends _ClassicPainter {
  _PolyrhythmPainter(
    super.heard, {
    required super.accent,
    required super.width,
  });

  static const _largest = 64.0;
  static const _between = 6.0;
  static const _ring = 4.0;

  late final _cycle = PolyrhythmCycle(heard);
  late final double _size = min(
    _largest,
    (width - _between * _cycle.most) / (_cycle.most + 1),
  );

  @override
  double get height => 2 * _size + _ClassicPainter.gap * 2;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = [
      (_cycle.main, _cycle.heardMain, true),
      (_cycle.secondary, _cycle.heardSecondary, false),
    ];
    for (final (row, (pulses, heardPulse, isMain)) in rows.indexed) {
      final y = row * (_size + _ClassicPainter.gap * 2) + _size / 2;
      for (final (index, position) in pulses.indexed) {
        final x = _size / 2 + position / _cycle.length * (size.width - _size);
        final isHeard = index == heardPulse;
        if (isMain) {
          canvas.drawCircle(
            Offset(x, y),
            _size / 2,
            Paint()..color = isHeard ? accent : AppColors.grid,
          );
        } else {
          canvas.drawCircle(
            Offset(x, y),
            (_size - _ring) / 2,
            Paint()
              ..color = isHeard ? AppColors.white : AppColors.grid
              ..style = PaintingStyle.stroke
              ..strokeWidth = _ring,
          );
        }
      }
    }
  }
}
