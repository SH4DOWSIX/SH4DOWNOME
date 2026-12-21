import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings.dart';
import '../../engine/engine.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/play_bar.dart';
import '../../shared/style_screen.dart';
import '../../shared/theme.dart';
import 'classic_style.dart';
import 'dial_style.dart';
import 'polyrhythm_style.dart';
import 'pulse_style.dart';
import 'score_style.dart';
import 'sweep_style.dart';

/// The beat, large enough to see from a distance, in the style the user chose.
class BeatWindowScreen extends ConsumerStatefulWidget {
  const BeatWindowScreen({this.onClose, super.key});

  /// Without it, the Beat Window is in its own window, and has no buttons.
  final VoidCallback? onClose;

  @override
  ConsumerState<BeatWindowScreen> createState() => _BeatWindowScreenState();
}

class _BeatWindowScreenState extends ConsumerState<BeatWindowScreen> {
  var _isChoosingStyle = false;

  void _chooseStyle({required bool isChoosing}) =>
      setState(() => _isChoosingStyle = isChoosing);

  @override
  Widget build(BuildContext context) {
    final section = ref.watch(
      statusProvider.select((status) => status.value?.section),
    );
    // Until the main window has said something, there is nothing to show.
    if (section == null) return const SizedBox.shrink();
    final isPolyrhythm = section.polyrhythm != null;
    final style = _styleOf(
      ref.watch(
        statusProvider.select(
          (status) => isPolyrhythm
              ? status.value?.polyrhythmStyle
              : status.value?.style,
        ),
      ),
      isPolyrhythm: isPolyrhythm,
    );
    final onClose = widget.onClose;
    if (onClose != null && _isChoosingStyle) {
      return StyleScreen(
        forPolyrhythm: isPolyrhythm,
        onClose: () => _chooseStyle(isChoosing: false),
      );
    }
    final scaled = _Scaled(
      child: Column(
        children: [
          _Header(
            label: section.label,
            style: style,
            onStylePressed: onClose == null
                ? null
                : () => _chooseStyle(isChoosing: true),
          ),
          Expanded(child: _styleView(style, section)),
        ],
      ),
    );
    final view = style == BeatStyle.stage
        ? StageFlash(section: section, child: scaled)
        : scaled;
    if (onClose == null) return view;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: FocusScope(
        autofocus: true,
        child: ColoredBox(
          color: AppColors.beatWindow,
          child: Column(
            children: [
              Expanded(child: view),
              PlayBar(
                icon: AppIcons.down,
                iconLabel: 'Close Beat Window',
                onIconPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A style that cannot draw this kind of rhythm gives way to the Dial, which draws every kind.
  static BeatStyle _styleOf(BeatStyle? style, {required bool isPolyrhythm}) {
    final fitting = isPolyrhythm ? polyrhythmStyles : plainStyles;
    return fitting.contains(style) ? style! : BeatStyle.dial;
  }

  static Widget _styleView(BeatStyle style, Section section) => switch (style) {
    BeatStyle.dial => DialStyle(section),
    BeatStyle.score => ScoreStyle(section),
    BeatStyle.classic => ClassicStyle(section),
    BeatStyle.pulse => PulseStyle(section),
    BeatStyle.sweep => SweepStyle(section),
    BeatStyle.lcd => LcdStyle(section),
    BeatStyle.stage => StageStyle(section),
    BeatStyle.polyrhythm => PolyrhythmStyle(section),
  };
}

/// Draws everything as large as the window allows.
class _Scaled extends StatelessWidget {
  const _Scaled({required this.child});

  /// The room that the design needs at its own size.
  static const _designSize = Size(390, 620);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, room) {
        final scale = min(
          room.maxWidth / _designSize.width,
          room.maxHeight / _designSize.height,
        );
        // A window can be without any size while it opens.
        if (scale <= 0) return const SizedBox.shrink();
        return FittedBox(
          child: SizedBox.fromSize(size: room.biggest / scale, child: child),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.label,
    required this.style,
    required this.onStylePressed,
  });

  static const _height = 56.0;

  final String label;
  final BeatStyle style;

  /// Without it, there is no button.
  final VoidCallback? onStylePressed;

  @override
  Widget build(BuildContext context) {
    final onStylePressed = this.onStylePressed;
    return Container(
      height: _height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.strong.copyWith(fontSize: 18),
            ),
          ),
          if (onStylePressed != null)
            TextButton(
              label: 'Style: ${styleNames[style]}',
              fontWeight: FontWeight.w400,
              textColor: AppColors.quietText,
              padding: EdgeInsets.zero,
              onPressed: onStylePressed,
            ),
        ],
      ),
    );
  }
}
