import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../data/rhythm_editor.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/theme.dart';
import 'locked.dart';
import 'polyrhythm_tab.dart';
import 'subdivision_tab.dart';
import 'time_tab.dart';

enum RhythmTab {
  time('Time'),
  subdivision('Subdivision'),
  polyrhythm('Polyrhythm');

  const RhythmTab(this.label);

  final String label;
}

/// Everything about how the chosen section goes, apart from its tempo.
class RhythmScreen extends ConsumerStatefulWidget {
  const RhythmScreen({
    required this.tab,
    required this.onClose,
    required this.onOpenPatternEditor,
    super.key,
  });

  /// The one to open with. Another one opens when this widget is replaced.
  final RhythmTab tab;
  final VoidCallback onClose;

  /// With the place of the saved pattern to change, or null for a new one.
  final ValueChanged<int?> onOpenPatternEditor;

  @override
  ConsumerState<RhythmScreen> createState() => _RhythmScreenState();
}

class _RhythmScreenState extends ConsumerState<RhythmScreen> {
  late var _tab = widget.tab;

  @override
  void didUpdateWidget(RhythmScreen old) {
    super.didUpdateWidget(old);
    _tab = widget.tab;
  }

  @override
  Widget build(BuildContext context) {
    final editor = ref.watch(rhythmEditorProvider);
    return Sheet(
      title: 'Rhythm',
      onClose: () {
        editor.undo();
        widget.onClose();
      },
      onDone: widget.onClose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Tabs(chosen: _tab, onChosen: (tab) => setState(() => _tab = tab)),
          Expanded(
            child: SheetContent(
              // Each tab starts at its top.
              key: ValueKey(_tab),
              child: switch (_tab) {
                RhythmTab.time => const TimeTab(),
                RhythmTab.subdivision => SubdivisionTab(
                  onOpenPatternEditor: widget.onOpenPatternEditor,
                ),
                // It cannot be changed while the speed trainer runs, as in the Qt app.
                RhythmTab.polyrhythm => Locked(
                  isLocked: ref.watch(isSpeedTrainerRunningProvider),
                  child: const PolyrhythmTab(),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.chosen, required this.onChosen});

  static const _height = 44.0;
  static const _markHeight = 2.0;

  final RhythmTab chosen;
  final ValueChanged<RhythmTab> onChosen;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _height + 1,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final tab in RhythmTab.values)
            Expanded(child: _tab(context, tab, isChosen: tab == chosen)),
        ],
      ),
    );
  }

  Widget _tab(BuildContext context, RhythmTab tab, {required bool isChosen}) =>
      Pressable(
        label: tab.label,
        isSelected: isChosen,
        onPressed: () => onChosen(tab),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: isChosen
                ? Border(
                    bottom: BorderSide(
                      color: Accent.of(context),
                      width: _markHeight,
                    ),
                  )
                : null,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tab.label,
                style: AppText.strong.copyWith(
                  color: isChosen ? AppColors.white : AppColors.quietText,
                ),
              ),
            ),
          ),
        ),
      );
}
