import 'package:flutter/widgets.dart';

import '../../data/pattern_draft.dart';
import '../../data/pattern_editor.dart';
import '../../engine/engine.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/notation/glyph.dart';
import '../../shared/notation/notation.dart';
import '../../shared/theme.dart';
import 'note_name.dart';

/// Below the music: the note to add next, or the one being changed, and common rhythms.
class NotePanel extends StatelessWidget {
  const NotePanel({
    required this.draft,
    required this.editor,
    required this.canWrite,
    super.key,
  });

  static const _gap = 4.0;

  final PatternDraft draft;
  final PatternEditor editor;
  final bool Function(Note) canWrite;

  @override
  Widget build(BuildContext context) {
    final note = draft.chosen;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          _heading(note),
          _row(68, [
            for (final value in NoteValue.values)
              Expanded(
                child: _ValueButton(value: value, chosen: note, editor: editor),
              ),
          ]),
          _row(46, [
            Expanded(
              child: _Choice(
                label: 'Rest',
                icon: const _Icon(_IconKind.rest),
                isOn: note.stroke == Stroke.rest,
                onPressed: editor.switchRest,
              ),
            ),
            Expanded(
              child: _Choice(
                label: 'Dotted',
                icon: const _Icon(_IconKind.dot),
                isOn: note.isDotted,
                onPressed: note.canBeDotted(canWrite) ? editor.switchDot : null,
              ),
            ),
            Expanded(
              child: _Choice(
                label: 'Accent',
                icon: const _Icon(_IconKind.accent),
                isOn: note.stroke == Stroke.accent,
                onPressed: note.canBeAccented ? editor.switchAccent : null,
              ),
            ),
          ]),
          _tuplets(note),
          SizedBox(
            height: 52,
            child: draft.selected == null ? _add(note) : _changing(),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: _row(44, [
              for (final rhythm in _commonRhythms)
                Expanded(
                  flex: rhythm.width,
                  child: _RhythmButton(
                    rhythm: rhythm,
                    onPressed: () => editor.addAll(rhythm.notes),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _heading(Note note) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    spacing: 10,
    children: [
      Text(switch (draft.selected) {
        final index? => 'Change note ${index + 1}',
        null => 'Next note',
      }, style: AppText.strong.copyWith(fontSize: 18)),
      Expanded(
        child: Text(
          fullNameOf(note),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.quietText),
        ),
      ),
    ],
  );

  Widget _row(double height, List<Widget> children) => SizedBox(
    height: height,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: children,
    ),
  );

  Widget _tuplets(Note note) => _row(44, [
    const SizedBox(
      width: 50,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text('Tuplet', style: TextStyle(color: AppColors.quietText)),
      ),
    ),
    for (final number in [null, 2, 3, 4, 5, 6, 7, 8, 9])
      Expanded(
        child: _Choice(
          label: number == null ? 'Off' : '$number',
          meaning: number == null ? 'No tuplet' : 'Tuplet of $number',
          isOn: note.tuplet == number,
          onPressed: number == null || note.canBeInTuplet(number, canWrite)
              ? () => editor.changeTuplet(number)
              : null,
        ),
      ),
  ]);

  Widget _add(Note note) => Pressable(
    label: 'Add ${nameOf(note)}',
    onPressed: editor.add,
    child: ColoredBox(
      color: AppColors.light,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          SizedBox(
            width: 34,
            height: 38,
            child: FittedBox(
              child: Notation([note], height: 40, color: AppColors.background),
            ),
          ),
          Flexible(
            child: Text(
              'Add ${nameOf(note)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.strong.copyWith(
                fontSize: 19,
                color: AppColors.background,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _changing() => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: _gap,
    children: [
      Expanded(child: _outlined('Remove', editor.remove)),
      Expanded(child: _outlined('Insert after', editor.insertAfter)),
      Expanded(
        child: TextButton(
          label: 'Done',
          fontSize: 17,
          color: AppColors.light,
          textColor: AppColors.background,
          onPressed: editor.deselect,
        ),
      ),
    ],
  );

  static Widget _outlined(String label, VoidCallback onPressed) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.strongOutline),
    ),
    child: TextButton(label: label, fontSize: 17, onPressed: onPressed),
  );
}

/// One of the seven note values. It shows a rest when the note is a rest.
class _ValueButton extends StatelessWidget {
  const _ValueButton({
    required this.value,
    required this.chosen,
    required this.editor,
  });

  static const _captions = ['1', '½', '¼', '⅛', '16th', '32nd', '64th'];

  final NoteValue value;
  final Note chosen;
  final PatternEditor editor;

  @override
  Widget build(BuildContext context) {
    final isOn = value == chosen.value;
    final shown = Note(
      value: value,
      isDotted: false,
      stroke: chosen.stroke == Stroke.rest ? Stroke.rest : Stroke.normal,
    );
    final color = isOn ? AppColors.background : AppColors.light;
    return Pressable(
      label: nameOf(shown),
      isSelected: isOn,
      onPressed: () => editor.changeValue(value),
      child: ColoredBox(
        color: isOn ? AppColors.light : AppColors.selected,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: color, fontSize: 14, height: 1),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: 44,
                child: FittedBox(child: Notation([shown], height: 44)),
              ),
              Text(_captions[value.index]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Switches something on or off, or chooses a tuplet.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.isOn,
    required this.onPressed,
    this.meaning,
    this.icon,
  });

  final String label;
  final String? meaning;
  final Widget? icon;
  final bool isOn;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final color = isOn ? AppColors.background : AppColors.light;
    final icon = this.icon;
    return Disabled(
      isDisabled: onPressed == null,
      child: Pressable(
        label: meaning ?? label,
        isOn: isOn,
        onPressed: onPressed,
        child: ColoredBox(
          color: isOn ? AppColors.light : AppColors.selected,
          child: DefaultTextStyle.merge(
            style: AppText.strong.copyWith(fontSize: 17, color: color),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 9,
              children: [
                ?icon,
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _IconKind { rest, dot, accent }

/// The small pictures of Rest, Dotted and Accent, 18 by 22.
class _Icon extends StatelessWidget {
  const _Icon(this.kind);

  final _IconKind kind;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(18, 22),
    painter: _IconPainter(kind, DefaultTextStyle.of(context).style.color!),
  );
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.kind, this.color);

  static const _restScale = 0.026;
  static const _headScale = 0.031;

  final _IconKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    void glyph(Glyph glyph, Offset at, double scale) => canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale, -scale)
      ..drawPath(glyph.path, ink)
      ..restore();
    switch (kind) {
      case _IconKind.rest:
        glyph(Glyph.quarterRest, const Offset(4, 12), _restScale);
      case _IconKind.dot:
        glyph(Glyph.filledHead, const Offset(2, 13), _headScale);
        canvas.drawCircle(const Offset(15.5, 12), 2, ink);
      case _IconKind.accent:
        canvas.drawPath(
          Path()
            ..moveTo(2, 6)
            ..lineTo(16, 11)
            ..lineTo(2, 16),
          ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.kind != kind || old.color != color;
}

/// A rhythm that is often used, added in one press.
class _Rhythm {
  const _Rhythm(this.name, this.width, this.notes);

  final String name;

  /// How much of the row it takes, as in the design.
  final int width;
  final List<Note> notes;
}

Note _note(NoteValue value, {bool isDotted = false, int? tuplet}) => Note(
  value: value,
  isDotted: isDotted,
  tuplet: tuplet,
  stroke: Stroke.normal,
);

final _eighth = _note(NoteValue.eighth);
final _sixteenth = _note(NoteValue.sixteenth);
final _dottedEighth = _note(NoteValue.eighth, isDotted: true);
final _triplet = _note(NoteValue.eighth, tuplet: 3);

final _commonRhythms = [
  _Rhythm('two eighths', 32, [_eighth, _eighth]),
  _Rhythm('four 16ths', 52, [_sixteenth, _sixteenth, _sixteenth, _sixteenth]),
  _Rhythm('eighth and two 16ths', 42, [_eighth, _sixteenth, _sixteenth]),
  _Rhythm('two 16ths and eighth', 42, [_sixteenth, _sixteenth, _eighth]),
  _Rhythm('eighth triplet', 42, [_triplet, _triplet, _triplet]),
  _Rhythm('dotted eighth and 16th', 32, [_dottedEighth, _sixteenth]),
  _Rhythm('16th and dotted eighth', 32, [_sixteenth, _dottedEighth]),
];

class _RhythmButton extends StatelessWidget {
  const _RhythmButton({required this.rhythm, required this.onPressed});

  final _Rhythm rhythm;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    label: 'Add ${rhythm.name}',
    onPressed: onPressed,
    child: ColoredBox(
      color: AppColors.selected,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: FittedBox(child: Notation(rhythm.notes, height: 30)),
      ),
    ),
  );
}
