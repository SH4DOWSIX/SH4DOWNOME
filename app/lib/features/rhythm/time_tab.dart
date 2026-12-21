import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../data/rhythm_editor.dart';
import '../../engine/engine.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/choice_grid.dart';
import '../../shared/controls/setting_row.dart';
import '../../shared/controls/stepper.dart';
import '../../shared/theme.dart';
import 'rhythm_dial.dart';
import 'titled.dart';

/// Chooses the time signature.
class TimeTab extends ConsumerWidget {
  const TimeTab({super.key});

  static const _common = [(2, 4), (3, 4), (4, 4), (5, 4), (3, 8), (6, 8)];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (top, bottom) = ref.watch(
      pieceProvider.select(
        (piece) => (piece.section.timeTop, piece.section.timeBottom),
      ),
    );
    final change = ref.read(rhythmEditorProvider).changeTime;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 24,
      children: [
        const SizedBox(height: 4),
        RhythmDial(size: 300, child: DialText('$top/$bottom', size: 92)),
        DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.lines)),
          ),
          child: Column(
            children: [
              SettingRow(
                label: 'Beats per bar',
                child: Stepper(
                  label: 'Beats per bar',
                  value: top,
                  min: 1,
                  max: Engine.mostBeats,
                  onChanged: (top) => change(top, bottom),
                ),
              ),
              SettingRow(
                label: 'Note value',
                child: Stepper.among(
                  Engine.noteValues,
                  label: 'Note value',
                  value: bottom,
                  onChanged: (bottom) => change(top, bottom),
                ),
              ),
            ],
          ),
        ),
        Titled(
          title: 'Common',
          child: ChoiceGrid(
            columns: 3,
            rowHeight: 52,
            children: [
              for (final time in _common)
                TextButton(
                  label: '${time.$1}/${time.$2}',
                  isOn: time == (top, bottom),
                  onPressed: () => change(time.$1, time.$2),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
