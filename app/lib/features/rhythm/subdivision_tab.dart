import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../data/rhythm_editor.dart';
import '../../engine/engine.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/choice_grid.dart';
import '../../shared/dial/dial_marks.dart';
import '../../shared/notation/notation.dart';
import 'locked.dart';
import 'pattern_grid.dart';
import 'rhythm_dial.dart';
import 'titled.dart';

/// Chooses what plays on every beat, and which beats and notes stand out or are silent.
class SubdivisionTab extends ConsumerWidget {
  const SubdivisionTab({required this.onOpenPatternEditor, super.key});

  static const _notationHeight = 46.0;

  /// With the place of the saved pattern to change, or null for a new one.
  final ValueChanged<int?> onOpenPatternEditor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(pieceProvider.select((piece) => piece.section));
    final editor = ref.read(rhythmEditorProvider);
    final notes = section.notes;
    // A custom pattern has its own accents and rests, and a polyrhythm has none.
    final isAdjustable = !section.isCustom && section.polyrhythm == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        const SizedBox.shrink(),
        RhythmDial(
          size: 214,
          onBeatPressed: isAdjustable ? editor.switchAccent : null,
          onNotePressed: isAdjustable
              ? (note) => editor.switchRest(note % notes.length)
              : null,
          child: switch (section.polyrhythm) {
            null => Notation(notes, height: _notationHeight),
            final ratio => DialText(
              '${ratio.main}:${ratio.secondary}',
              size: 68,
            ),
          },
        ),
        // A subdivision would take the place of the polyrhythm.
        Locked(
          isLocked:
              section.polyrhythm != null &&
              ref.watch(isSpeedTrainerRunningProvider),
          child: PatternGrid(onOpenPatternEditor: onOpenPatternEditor),
        ),
        if (isAdjustable) ...[
          Titled(
            title: 'Accent a beat',
            hint: 'or tap the outer ring',
            child: _Numbers(
              count: _beatsOf(ref, section),
              meaning: 'Accent beat',
              isOn: (beat) => section.accents.elementAtOrNull(beat) ?? false,
              onPressed: editor.switchAccent,
            ),
          ),
          Titled(
            title: 'Silence a note',
            hint: 'or tap a tick',
            child: _Numbers(
              count: notes.length,
              meaning: 'Silence note',
              isOn: (note) => notes[note].stroke == Stroke.rest,
              onPressed: editor.switchRest,
            ),
          ),
        ],
      ],
    );
  }

  static int _beatsOf(WidgetRef ref, Section section) =>
      DialMarks(section, ref.read(engineProvider).barOf(section)).beats;
}

/// A button for each number from 1, in as few rows as fit.
class _Numbers extends StatelessWidget {
  const _Numbers({
    required this.count,
    required this.meaning,
    required this.isOn,
    required this.onPressed,
  });

  /// On a phone, more would be too narrow for a finger.
  static const _mostInARow = 8;

  final int count;

  /// What a screen reader says before the number.
  final String meaning;
  final bool Function(int index) isOn;
  final ValueChanged<int> onPressed;

  @override
  Widget build(BuildContext context) {
    final rows = (count / _mostInARow).ceil();
    return ChoiceGrid(
      columns: (count / rows).ceil(),
      rowHeight: 44,
      children: [
        for (var index = 0; index < count; index++)
          TextButton(
            label: '${index + 1}',
            meaning: '$meaning ${index + 1}',
            padding: EdgeInsets.zero,
            isOn: isOn(index),
            onPressed: () => onPressed(index),
          ),
      ],
    );
  }
}
