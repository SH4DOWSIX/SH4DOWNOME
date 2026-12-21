import 'package:flutter/widgets.dart';

import '../../shared/controls/app_icon.dart';
import '../../shared/dial/dial.dart';
import '../../shared/play_bar.dart';
import '../../shared/theme.dart';
import 'dial_area.dart';
import 'message_line.dart';
import 'piece_header.dart';
import 'practice_bar.dart';
import 'section_list.dart';
import 'tempo_ruler.dart';

/// The main screen: the piece with its sections, and the dial with everything to play it.
class PlayerScreen extends StatelessWidget {
  const PlayerScreen({
    required this.onSettingsPressed,
    required this.onBeatWindowPressed,
    super.key,
  });

  /// With the line on its right.
  static const _sectionsWidth = 381.0;
  static const _dialWidth = 560.0;

  final VoidCallback onSettingsPressed;
  final VoidCallback onBeatWindowPressed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, room) => room.maxWidth >= _sectionsWidth + _dialWidth
          ? _wide(room.maxWidth)
          : _narrow(),
    );
  }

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
        PieceHeader(onSettingsPressed: onSettingsPressed),
        SizedBox(
          height: (height - others).clamp(0, DialArea.narrowHeight),
          child: const DialArea(size: DialSize.main),
        ),
        const TempoRuler(),
        const Expanded(child: SectionList()),
      ],
    );
  }

  /// Whatever is left over is shared one to two, as in the design.
  Widget _wide(double width) {
    final spare = width - _sectionsWidth - _dialWidth;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: (_sectionsWidth + spare / 3).roundToDouble(),
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: AppColors.lines)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PieceHeader(isWide: true, onSettingsPressed: onSettingsPressed),
              const Expanded(child: SectionList()),
            ],
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(child: DialArea(size: DialSize.wide)),
              const TempoRuler(),
              ..._bottom(AppIcons.window),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _bottom(AppIcons beatWindowIcon) => [
    const PracticeBar(),
    const MessageLine(),
    PlayBar(
      icon: beatWindowIcon,
      iconLabel: 'Beat Window',
      onIconPressed: onBeatWindowPressed,
    ),
  ];
}
