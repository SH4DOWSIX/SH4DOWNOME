import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/engine.dart';
import '../../shared/notation/engraving.dart';
import '../../shared/notation/notation.dart';
import '../../shared/notation/score_layout.dart';
import '../../shared/theme.dart';
import 'beat_info.dart';
import 'heard.dart';

/// The bar written out on a staff, with the note that is heard in the accent colour, and how to
/// count it below.
class ScoreStyle extends StatelessWidget {
  const ScoreStyle(this.section, {super.key});

  final Section section;

  @override
  Widget build(BuildContext context) {
    return HeardBuilder(
      section: section,
      builder: (context, heard) =>
          StyleLayout(section: section, bpm: heard.bpm, picture: _Score(heard)),
    );
  }
}

class _Score extends ConsumerWidget {
  const _Score(this.heard);

  /// The notes are laid out as if there were this much room, then made smaller to fit.
  static const _width = 560.0;

  /// Room for the clef and the time signature.
  static const _firstIndent = 62.0;
  static const _mostHeight = 260.0;

  final Heard heard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = heard.section;
    final bar = heard.bar;
    final notes = _notesOf(section, bar);
    if (notes == null) return const SizedBox.shrink();
    final beatsInBar = ref
        .read(engineProvider)
        .beatsInBar(section.timeTop, section.timeBottom);
    final layout = ScoreLayout(
      notes,
      positions: [for (final note in bar.notes) note.position],
      length: bar.length,
      beatsInBar: beatsInBar,
      beams: beamsOf(section.timeTop, section.timeBottom, beatsInBar),
      width: _width,
      firstIndent: _firstIndent,
    );
    final lines = layout.lines;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: _mostHeight),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Semantics(
          image: true,
          label: 'The bar as music',
          child: CustomPaint(
            size: Size(
              _width,
              lines.length * _ScorePainter.lineHeight +
                  (lines.length - 1) * ScoreLayout.betweenLines,
            ),
            painter: _ScorePainter(
              lines,
              heard: heard,
              time: (section.timeTop, section.timeBottom),
              accent: Accent.of(context),
            ),
          ),
        ),
      ),
    );
  }

  /// Every note of the bar as it is written, or null if the bar is not made of notes.
  static List<Note>? _notesOf(Section section, Bar bar) {
    final written = section.notes;
    if (written.isEmpty || bar.mainPulses.isNotEmpty) return null;
    // A subdivision is written for one beat, and played in every beat, with the beats' accents.
    return [
      for (final (index, played) in bar.notes.indexed)
        Note(
          value: written[index % written.length].value,
          isDotted: written[index % written.length].isDotted,
          tuplet: written[index % written.length].tuplet,
          stroke: played.stroke,
        ),
    ];
  }
}

class _ScorePainter extends CustomPainter {
  _ScorePainter(
    this.lines, {
    required this.heard,
    required this.time,
    required this.accent,
  });

  static const lineHeight = 128.0;

  /// One staff space, in pixels.
  static const _space = 11.0;
  static const _scale = _space / Engraving.space;
  static const _headY = 64.0;
  static const _staffTop = _headY - 2 * _space;
  static const _staffHeight = 4 * _space;
  static const _staffColor = Color(0xFF9BA0A7);
  static const _staffLine = 1.0;
  static const _numberSize = 15.0;

  /// From the left of a rest's place to the middle that [EngravingInk] draws it around.
  static const _restInset = 0.1 * Engraving.space + 4;
  static const _clefBars = [6.0, 14.0];
  static const _clefWidth = 4.5;
  static const _timeMiddle = 41.0;
  static const _timeSize = 31.0;
  static const _barline = 1.5;
  static const _finalBarline = 4.0;
  static const _finalGap = 3.0;
  static const _accentTop = 3.0;
  static const _accentSize = Size(14, 10);
  static const _accentLine = 2.0;
  static const _countBaseline = 120.0;
  static const _beatSize = 21.0;
  static const _syllableSize = 17.0;

  final List<ScoreLine> lines;
  final Heard heard;
  final (int, int) time;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final syllables = _syllablesOf(heard.bar);
    for (final (index, line) in lines.indexed) {
      canvas
        ..save()
        ..translate(0, index * (lineHeight + ScoreLayout.betweenLines));
      _staff(canvas, size.width);
      if (index == 0) _clefAndTime(canvas);
      _barlines(canvas, line, isLast: index == lines.length - 1);
      _notes(canvas, line, size.width);
      for (final note in line.notes) {
        final left = note.left + ScoreLayout.headInset;
        final color = note.index == heard.note ? accent : AppColors.light;
        if (note.note.stroke == Stroke.accent) _accent(canvas, left, color);
        final count = note.beat?.toString() ?? syllables[note.index];
        if (count != null && count.isNotEmpty) {
          _count(canvas, count, left, note: note.index);
        }
      }
      canvas.restore();
    }
  }

  void _staff(Canvas canvas, double width) {
    final paint = Paint()..color = _staffColor;
    for (var line = 0; line < 5; line++) {
      canvas.drawRect(
        Rect.fromLTWH(0, _staffTop + line * _space, width, _staffLine),
        paint,
      );
    }
  }

  /// The percussion clef, two thick lines on the middle of the staff, then the time signature.
  void _clefAndTime(Canvas canvas) {
    final ink = Paint()..color = AppColors.light;
    for (final left in _clefBars) {
      canvas.drawRect(
        Rect.fromLTWH(left, _staffTop + _space, _clefWidth, 2 * _space),
        ink,
      );
    }
    final style = AppText.normal
        .merge(AppText.strong)
        .copyWith(fontSize: _timeSize, height: 1);
    final (top, bottom) = time;
    _text(canvas, '$top', style, middle: _timeMiddle, baseline: _headY);
    _text(
      canvas,
      '$bottom',
      style,
      middle: _timeMiddle,
      baseline: _staffTop + _staffHeight,
    );
  }

  void _barlines(Canvas canvas, ScoreLine line, {required bool isLast}) {
    final ink = Paint()..color = AppColors.light;
    for (final (index, x) in line.barlines.indexed) {
      canvas.drawRect(
        Rect.fromLTWH(x, _staffTop, _barline, _staffHeight + _staffLine),
        ink,
      );
      if (isLast && index == line.barlines.length - 1) {
        canvas.drawRect(
          Rect.fromLTWH(
            x + _barline + _finalGap,
            _staffTop,
            _finalBarline,
            _staffHeight + _staffLine,
          ),
          ink,
        );
      }
    }
  }

  void _notes(Canvas canvas, ScoreLine line, double width) {
    if (line.notes.isEmpty) return;
    final first = line.notes.first.index;
    final engraving = Engraving.placed(
      [for (final note in line.notes) note.note],
      heads: [for (final note in line.notes) _headOf(note)],
      groups: [
        for (final group in line.groups)
          [for (final index in group) index - first],
      ],
      width: width / _scale,
    );
    canvas
      ..save()
      ..translate(0, _headY - Engraving.headY * _scale)
      ..scale(_scale);
    EngravingInk(
      engraving,
      numberStyle: AppText.normal
          .merge(AppText.strong)
          .copyWith(fontSize: _numberSize / _scale),
      colorOf: (index) => first + index == heard.note ? accent : null,
    ).paint(canvas);
    canvas.restore();
  }

  static double _headOf(ScoreNote note) {
    final left = (note.left + ScoreLayout.headInset) / _scale;
    return note.note.stroke == Stroke.rest
        ? left + _restInset
        : left + headWidth(note.note.value) / 2;
  }

  void _accent(Canvas canvas, double left, Color color) {
    canvas.drawPath(
      Path()
        ..moveTo(left, _accentTop)
        ..relativeLineTo(_accentSize.width, _accentSize.height / 2)
        ..relativeLineTo(-_accentSize.width, _accentSize.height / 2),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _accentLine,
    );
  }

  void _count(Canvas canvas, String count, double left, {required int note}) {
    final isHeard = note == heard.note;
    final isBeat = int.tryParse(count) != null;
    _text(
      canvas,
      count,
      AppText.normal.copyWith(
        fontSize: isBeat ? _beatSize : _syllableSize,
        color: isHeard ? accent : AppColors.light,
        fontWeight: isHeard ? FontWeight.w600 : FontWeight.w400,
        height: 1,
      ),
      middle: left + _space * .55,
      baseline: _countBaseline,
    );
  }

  void _text(
    Canvas canvas,
    String text,
    TextStyle style, {
    required double middle,
    required double baseline,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final top =
        baseline -
        painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter
      ..paint(canvas, Offset(middle - painter.width / 2, top))
      ..dispose();
  }

  @override
  bool shouldRepaint(_ScorePainter old) =>
      !identical(old.heard.bar, heard.bar) ||
      old.heard.note != heard.note ||
      old.time != time ||
      old.accent != accent;
}

/// How the notes between beats are counted: "e & a" in 16ths, "&" in 8ths and "& a" in thirds
/// of a beat. A beat split in another way has none.
List<String?> _syllablesOf(Bar bar) {
  const same = 1e-6;
  String? syllableAt(double part, List<(double, String)> counting) => counting
      .where((syllable) => (syllable.$1 - part).abs() < same)
      .firstOrNull
      ?.$2;
  final syllables = List<String?>.filled(bar.notes.length, null);
  final byBeat = <int, List<int>>{};
  for (final (index, note) in bar.notes.indexed) {
    byBeat.putIfAbsent((note.position + same).floor(), () => []).add(index);
  }
  for (final MapEntry(key: beat, value: notes) in byBeat.entries) {
    final parts = [for (final index in notes) bar.notes[index].position - beat];
    final fitting = _counting.where(
      (counting) => parts.every((part) => syllableAt(part, counting) != null),
    );
    if (fitting.firstOrNull case final counting?) {
      for (final (place, index) in notes.indexed) {
        syllables[index] = syllableAt(parts[place], counting);
      }
    }
  }
  return syllables;
}

/// The beat itself has its number instead.
const _counting = [
  [(0.0, ''), (.25, 'e'), (.5, '&'), (.75, 'a')],
  [(0.0, ''), (1 / 3, '&'), (2 / 3, 'a')],
];
