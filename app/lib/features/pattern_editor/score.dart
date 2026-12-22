import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/notation/engraving.dart';
import '../../shared/notation/notation.dart';
import '../../shared/notation/score_layout.dart';
import '../../shared/theme.dart';
import 'note_name.dart';

/// The pattern being written, as sheet music in lines. Notes can be pressed to change them.
class Score extends StatelessWidget {
  const Score({
    required this.notes,
    required this.bar,
    required this.timeTop,
    required this.timeBottom,
    required this.beatsInBar,
    required this.selected,
    required this.heard,
    required this.showsCursor,
    required this.onSelect,
    required this.onDeselect,
    required this.controller,
    super.key,
  });

  static const _above = 14.0;
  static const _below = 6.0;
  static const _padding = EdgeInsets.fromLTRB(16, _above, 16, _below);

  /// One line of notes.
  static const smallestHeight = ScoreLayout.lineHeight + _above + _below;

  final List<Note> notes;

  /// Where the notes are. Null without notes.
  final Bar? bar;
  final int timeTop;
  final int timeBottom;
  final int beatsInBar;

  /// The place of the note being changed.
  final int? selected;

  /// The place of the note being heard.
  final int? heard;

  /// Where the next note goes.
  final bool showsCursor;
  final ValueChanged<int> onSelect;
  final VoidCallback onDeselect;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onDeselect,
      child: LayoutBuilder(
        builder: (context, room) {
          final width = room.maxWidth - _padding.horizontal;
          final layout = ScoreLayout(
            notes,
            positions: [
              for (final note in bar?.notes ?? const <BarNote>[]) note.position,
            ],
            length: bar?.length ?? 0,
            beatsInBar: beatsInBar,
            beams: beamsOf(timeTop, timeBottom, beatsInBar),
            width: width,
          );
          return SingleChildScrollView(
            controller: controller,
            padding: _padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: ScoreLayout.betweenLines,
              children: [
                for (final line in layout.lines) _line(context, line, width),
                if (notes.isEmpty)
                  const Text(
                    'Choose a note below, then tap Add.',
                    style: TextStyle(fontSize: 17, color: AppColors.quietText),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _line(BuildContext context, ScoreLine line, double width) => SizedBox(
    width: width,
    height: ScoreLayout.lineHeight,
    child: Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _LinePainter(
              line,
              time: (timeTop, timeBottom),
              selected: selected,
              heard: heard,
              showsCursor: showsCursor,
              accent: Accent.of(context),
              heardColour: Accent.heardOf(context),
            ),
          ),
        ),
        for (final note in line.notes)
          Positioned(
            left: note.left,
            width: note.width,
            top: 0,
            bottom: 0,
            child: Pressable(
              label: 'Note ${note.index + 1}: ${fullNameOf(note.note)}',
              isSelected: note.index == selected,
              onPressed: () => onSelect(note.index),
              child: const SizedBox.expand(),
            ),
          ),
      ],
    ),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(
    this.line, {
    required this.time,
    required this.selected,
    required this.heard,
    required this.showsCursor,
    required this.accent,
    required this.heardColour,
  });

  /// One staff space, in pixels.
  static const _space = 11.0;
  static const _scale = _space / Engraving.space;
  static const _headY = 64.0;
  static const _numberSize = 15.0;

  /// From the left of a rest's place to the middle that [EngravingInk] draws it around.
  static const _restInset = 0.1 * Engraving.space + 4;
  static const _selection = Color(0xFF343A41);
  static const _selectionTop = 4.0;
  static const _selectionHeight = 82.0;
  static const _underline = 3.0;
  static const _widestSelection = 40.0;
  static const _barlineTop = 25.0;
  static const _barlineWidth = 1.5;
  static const _barlineHeight = 46.0;
  static const _cursorTop = 18.0;
  static const _cursorWidth = 2.5;
  static const _cursorHeight = 60.0;
  static const _accentTop = 77.0;
  static const _accentSize = Size(13, 9);
  static const _accentLine = 1.8;
  static const _beatBaseline = 106.0;
  static const _timeMiddle = 11.0;
  static const _timeBaselines = [46.0, 65.0];

  final ScoreLine line;
  final (int, int) time;
  final int? selected;
  final int? heard;
  final bool showsCursor;
  final Color accent;
  final Color heardColour;

  Color _colorOf(Note note, int index) =>
      index == heard ? heardColour : AppColors.light;

  @override
  void paint(Canvas canvas, Size size) {
    _selectionBox(canvas);
    if (line.hasTimeSignature) _timeSignature(canvas);
    final barline = Paint()..color = AppColors.strongOutline;
    for (final x in line.barlines) {
      canvas.drawRect(
        Rect.fromLTWH(x, _barlineTop, _barlineWidth, _barlineHeight),
        barline,
      );
    }
    _notes(canvas, size);
    for (final note in line.notes) {
      final left = note.left + ScoreLayout.headInset;
      if (note.note.stroke == Stroke.accent) {
        _accent(canvas, left, _colorOf(note.note, note.index));
      }
      if (note.beat case final beat?) _beatNumber(canvas, left, beat);
    }
    if (line.cursor case final x? when showsCursor) {
      canvas.drawRect(
        Rect.fromLTWH(x, _cursorTop, _cursorWidth, _cursorHeight),
        Paint()..color = accent,
      );
    }
  }

  void _selectionBox(Canvas canvas) {
    final note = line.notes.where((note) => note.index == selected).firstOrNull;
    if (note == null) return;
    final width = (note.width - 1).clamp(0.0, _widestSelection);
    final left = note.left + 1;
    canvas
      ..drawRect(
        Rect.fromLTWH(left, _selectionTop, width, _selectionHeight),
        Paint()..color = _selection,
      )
      ..drawRect(
        Rect.fromLTWH(
          left,
          _selectionTop + _selectionHeight,
          width,
          _underline,
        ),
        Paint()..color = AppColors.light,
      );
  }

  void _notes(Canvas canvas, Size size) {
    if (line.notes.isEmpty) return;
    final first = line.notes.first.index;
    final notes = [for (final note in line.notes) note.note];
    final engraving = Engraving.placed(
      notes,
      heads: [for (final note in line.notes) _headOf(note)],
      groups: [
        for (final group in line.groups)
          [for (final index in group) index - first],
      ],
      width: size.width / _scale,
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
      colorOf: (index) => first + index == heard ? heardColour : null,
    ).paint(canvas);
    canvas.restore();
  }

  /// The middle of a note's head, in the units of an engraving. A rest is a little further right,
  /// as in the design.
  static double _headOf(ScoreNote note) {
    final left = (note.left + ScoreLayout.headInset) / _scale;
    return note.note.stroke == Stroke.rest
        ? left + _restInset
        : left + headWidth(note.note.value) / 2;
  }

  void _accent(Canvas canvas, double left, Color color) {
    final start = Offset(left + 1, _accentTop);
    canvas.drawPath(
      Path()
        ..moveTo(start.dx, start.dy)
        ..relativeLineTo(_accentSize.width, _accentSize.height / 2)
        ..relativeLineTo(-_accentSize.width, _accentSize.height / 2),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _accentLine,
    );
  }

  void _beatNumber(Canvas canvas, double left, int beat) => _text(
    canvas,
    '$beat',
    AppText.normal.copyWith(fontSize: 13, color: AppColors.quietText),
    middle: left + _space * 0.65,
    baseline: _beatBaseline,
  );

  void _timeSignature(Canvas canvas) {
    final style = AppText.normal.merge(AppText.strong).copyWith(fontSize: 23);
    final (top, bottom) = time;
    for (final (index, number) in [top, bottom].indexed) {
      _text(
        canvas,
        '$number',
        style,
        middle: _timeMiddle,
        baseline: _timeBaselines[index],
      );
    }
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
    final above = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter
      ..paint(canvas, Offset(middle - painter.width / 2, baseline - above))
      ..dispose();
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.line != line ||
      old.time != time ||
      old.selected != selected ||
      old.heard != heard ||
      old.showsCursor != showsCursor ||
      old.accent != accent;
}
