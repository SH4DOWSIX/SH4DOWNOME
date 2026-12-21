import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../data/section_range.dart';
import '../../engine/engine.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/controls/setting_row.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/controls/stepper.dart';
import '../../shared/theme.dart';
import 'tempo_bars.dart';

/// Adds copies of the chosen section at evenly stepped tempos. Nothing changes until Add.
class SectionRangeScreen extends ConsumerStatefulWidget {
  const SectionRangeScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<SectionRangeScreen> createState() => _SectionRangeScreenState();
}

class _SectionRangeScreenState extends ConsumerState<SectionRangeScreen> {
  static const _chartHeight = 260.0;
  static const _addHeight = 60.0;
  static const _gap = SizedBox(height: 24);
  static const _noBreakSpace = '\u00A0';

  late var _range = SectionRange.startingAt(
    ref.read(pieceProvider).section.bpm,
  );

  void _change(SectionRange range) => setState(() => _range = range);

  void _add() {
    ref.read(pieceProvider.notifier).addRange(_range);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final label = ref.watch(pieceProvider.select((p) => p.section.label));
    final isLocked = ref.watch(isSpeedTrainerRunningProvider);
    final count = _range.newTempos.length;
    final canAdd = count > 0 && !isLocked;
    Widget tempo(String label, int value, ValueChanged<int> onChanged) =>
        SettingRow(
          label: label,
          child: Stepper(
            label: label,
            value: value,
            min: Engine.slowestTempo,
            max: Engine.fastestTempo,
            unit: 'BPM',
            onChanged: onChanged,
          ),
        );
    return Sheet(
      title: 'Add section range',
      onClose: widget.onClose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: _chartHeight,
                    child: TempoBars(
                      tempos: [_range.from, ..._range.newTempos],
                    ),
                  ),
                  _gap,
                  Container(
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.lines)),
                    ),
                    child: Column(
                      children: [
                        tempo(
                          'From',
                          _range.from,
                          (from) => _change(_range.copyWith(from: from)),
                        ),
                        tempo(
                          _range.isFalling ? 'Down to' : 'Up to',
                          _range.to,
                          (to) => _change(_range.copyWith(to: to)),
                        ),
                        SettingRow(
                          label: 'In steps of',
                          child: Stepper(
                            label: 'In steps of',
                            value: _range.step,
                            min: 1,
                            max: SectionRange.largestStep,
                            unit: 'BPM',
                            onChanged: (step) =>
                                _change(_range.copyWith(step: step)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _gap,
                  Text(
                    'New sections copy the time signature, rhythm and accents '
                    // The name is not broken over two lines.
                    'of ${label.replaceAll(' ', _noBreakSpace)}.',
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.45,
                      color: AppColors.quietText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: _addHeight,
            child: Disabled(
              isDisabled: !canAdd,
              child: TextButton(
                label: count == 1 ? 'Add 1 section' : 'Add $count sections',
                fontSize: 20,
                color: Accent.startOf(context),
                textColor: AppColors.white,
                onPressed: canAdd ? _add : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
