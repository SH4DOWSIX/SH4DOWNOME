import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/controls/app_icon.dart';
import '../../shared/dial/dial.dart';
import '../../shared/play_bar.dart';
import '../../shared/theme.dart';
import '../../shared/window_frame.dart';
import 'dial_area.dart';
import 'message_line.dart';
import 'piece_header.dart';
import 'practice_bar.dart';
import 'section_list.dart';
import 'tempo_ruler.dart';

/// The main screen: the piece with its sections, and the dial with everything to play it.
class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({
    required this.onPiecesPressed,
    required this.onNewPiecePressed,
    required this.onSettingsPressed,
    required this.onTimePressed,
    required this.onSubdivisionPressed,
    required this.onPolyrhythmPressed,
    required this.onAddRangePressed,
    required this.onPracticePressed,
    required this.onBeatWindowPressed,
    this.sheet,
    super.key,
  });

  /// With the line on its right.
  static const _sectionsWidth = 381.0;
  static const _dialWidth = 560.0;

  final VoidCallback onPiecesPressed;
  final VoidCallback onNewPiecePressed;
  final VoidCallback onSettingsPressed;
  final VoidCallback onTimePressed;
  final VoidCallback onSubdivisionPressed;
  final VoidCallback onPolyrhythmPressed;
  final VoidCallback onAddRangePressed;
  final VoidCallback onPracticePressed;
  final VoidCallback onBeatWindowPressed;

  /// Open over the main screen. In a wide window, it only takes the place of the sections.
  final Widget? sheet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasOwnWindows = ref.watch(hasOwnWindowsProvider);
    return LayoutBuilder(
      builder: (context, room) => _isWide(room)
          ? _wide(
              room.maxWidth,
              hasOwnWindows ? AppIcons.window : AppIcons.fullScreen,
            )
          : sheet ?? _narrow(),
    );
  }

  /// Also a phone on its side, which is not quite wide enough for the design, but far too low for
  /// the narrow layout.
  static bool _isWide(BoxConstraints room) =>
      room.maxWidth >= _sectionsWidth + _dialWidth ||
      room.maxWidth > room.maxHeight;

  Widget _narrow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(builder: (_, room) => _top(room.maxHeight)),
        ),
        ..._bottom(AppIcons.fullScreen),
      ],
    );
  }

  /// In a low window, the dial gets smaller first.
  Widget _top(double height) {
    const others =
        PieceHeader.narrowHeight +
        TempoRuler.height +
        SectionList.smallestHeight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(isWide: false),
        SizedBox(
          height: (height - others).clamp(0, DialArea.narrowHeight),
          child: _dial(DialSize.main),
        ),
        const TempoRuler(),
        Expanded(child: _sections()),
      ],
    );
  }

  /// Whatever is left over, or missing, is shared one to two, as in the design.
  Widget _wide(double width, AppIcons beatWindowIcon) {
    final spare = width - _sectionsWidth - _dialWidth;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: (_sectionsWidth + spare / 3).roundToDouble(),
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: AppColors.lines)),
          ),
          child:
              sheet ??
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(isWide: true),
                  Expanded(child: _sections()),
                ],
              ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _dial(DialSize.wide)),
              const TempoRuler(),
              ..._bottom(beatWindowIcon),
            ],
          ),
        ),
      ],
    );
  }

  Widget _header({required bool isWide}) => PieceHeader(
    isWide: isWide,
    onPiecesPressed: onPiecesPressed,
    onNewPiecePressed: onNewPiecePressed,
    onSettingsPressed: onSettingsPressed,
  );

  Widget _sections() => SectionList(onAddRangePressed: onAddRangePressed);

  Widget _dial(DialSize size) => DialArea(
    size: size,
    onTimePressed: onTimePressed,
    onSubdivisionPressed: onSubdivisionPressed,
    onPolyrhythmPressed: onPolyrhythmPressed,
  );

  List<Widget> _bottom(AppIcons beatWindowIcon) => [
    PracticeBar(onValuesPressed: onPracticePressed),
    const MessageLine(),
    PlayBar(
      icon: beatWindowIcon,
      iconLabel: 'Beat Window',
      onIconPressed: onBeatWindowPressed,
    ),
  ];
}
