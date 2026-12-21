import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../data/settings_editor.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/theme.dart';

/// The name of the piece, which opens the list of pieces, a new piece and the settings.
class PieceHeader extends ConsumerWidget {
  const PieceHeader({
    required this.onPiecesPressed,
    required this.onNewPiecePressed,
    required this.onSettingsPressed,
    this.isWide = false,
    super.key,
  });

  static const narrowHeight = 48.0;
  static const _wideHeight = 57.0;
  static const _buttonHeight = 44.0;

  final VoidCallback onPiecesPressed;
  final VoidCallback onNewPiecePressed;
  final VoidCallback onSettingsPressed;
  final bool isWide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(pieceProvider.select((piece) => piece.name));
    final isLocked = ref.watch(isSpeedTrainerRunningProvider);
    final wording = ref.watch(wordingProvider);
    return Container(
      height: isWide ? _wideHeight : narrowHeight,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: isWide
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.lines)),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              label: '${wording.one}: $name',
              onPressed: onPiecesPressed,
              child: SizedBox(
                height: _buttonHeight,
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.strong.copyWith(
                          fontSize: isWide ? 22 : 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const AppIcon(AppIcons.down, size: 18),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: AppIcons.plus,
            label: 'New ${wording.oneInText}',
            onPressed: isLocked ? null : onNewPiecePressed,
          ),
          IconButton(
            icon: AppIcons.settings,
            label: 'Settings',
            onPressed: onSettingsPressed,
          ),
        ],
      ),
    );
  }
}
