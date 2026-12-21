import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/engine.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/play_bar.dart';
import '../../shared/theme.dart';
import 'dial_style.dart';

/// The beat, large enough to see from a distance.
class BeatWindowScreen extends ConsumerWidget {
  const BeatWindowScreen({this.onClose, super.key});

  /// Without it, the Beat Window is in its own window, and has no buttons.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(
      statusProvider.select((status) => status.value?.section),
    );
    // Until the main window has said something, there is nothing to show.
    if (section == null) return const SizedBox.shrink();
    final onClose = this.onClose;
    final view = _Scaled(
      child: Column(
        children: [
          _Header(label: section.label, hasButtons: onClose != null),
          Expanded(child: DialStyle(section)),
        ],
      ),
    );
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
  const _Header({required this.label, required this.hasButtons});

  static const _height = 56.0;

  final String label;
  final bool hasButtons;

  @override
  Widget build(BuildContext context) {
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
          // The other styles come in phase 5.
          if (hasButtons)
            const TextButton(
              label: 'Style: Dial',
              fontWeight: FontWeight.w400,
              textColor: AppColors.quietText,
              padding: EdgeInsets.zero,
              onPressed: null,
            ),
        ],
      ),
    );
  }
}
