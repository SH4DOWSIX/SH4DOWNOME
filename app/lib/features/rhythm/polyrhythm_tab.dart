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

/// Switches the polyrhythm on and off, and chooses its ratio. A change while it is off switches
/// it on, so that it is heard.
class PolyrhythmTab extends ConsumerWidget {
  const PolyrhythmTab({super.key});

  static const _common = [(3, 2), (4, 3), (5, 4), (5, 3), (7, 4)];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(
      pieceProvider.select((piece) => piece.section.polyrhythm),
    );
    final Polyrhythm ratio = playing ?? ref.watch(lastPolyrhythmProvider);
    final isOn = playing != null;
    final editor = ref.read(rhythmEditorProvider);
    void change({int? main, int? secondary, bool? isPerBeat}) =>
        editor.changePolyrhythm(
          Polyrhythm(
            main: main ?? ratio.main,
            secondary: secondary ?? ratio.secondary,
            isPerBeat: isPerBeat ?? ratio.isPerBeat,
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        const SizedBox.shrink(),
        RhythmDial(
          size: 264,
          child: DialText(
            isOn ? '${ratio.main}:${ratio.secondary}' : 'Off',
            size: 84,
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.lines)),
          ),
          child: Column(
            children: [
              SwitchRow(
                label: 'Polyrhythm',
                isOn: isOn,
                onChanged: (_) => editor.switchPolyrhythm(),
              ),
              for (final (label, value, isMain) in [
                ('Main beats', ratio.main, true),
                ('Against', ratio.secondary, false),
              ])
                SettingRow(
                  label: label,
                  child: Stepper(
                    label: label,
                    value: value,
                    min: Engine.fewestPulses,
                    max: Engine.mostPulses,
                    onChanged: (pulses) => isMain
                        ? change(main: pulses)
                        : change(secondary: pulses),
                  ),
                ),
            ],
          ),
        ),
        Titled(
          title: 'Fits into',
          child: ChoiceGrid(
            columns: 2,
            rowHeight: 44,
            children: [
              for (final (label, isPerBeat) in [
                ('Each beat', true),
                ('Whole bar', false),
              ])
                TextButton(
                  label: label,
                  isOn: isOn && ratio.isPerBeat == isPerBeat,
                  onPressed: () => change(isPerBeat: isPerBeat),
                ),
            ],
          ),
        ),
        Titled(
          title: 'Common ratios',
          child: ChoiceGrid(
            columns: _common.length,
            rowHeight: 44,
            children: [
              for (final (main, secondary) in _common)
                TextButton(
                  label: '$main:$secondary',
                  padding: EdgeInsets.zero,
                  isOn:
                      isOn &&
                      (main, secondary) == (ratio.main, ratio.secondary),
                  onPressed: () => change(main: main, secondary: secondary),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
