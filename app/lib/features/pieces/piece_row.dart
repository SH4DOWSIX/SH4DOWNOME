import 'package:flutter/widgets.dart';

import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/theme.dart';

/// One piece in the list. Press it to open it. The dots show Rename and Delete below it.
class PieceRow extends StatelessWidget {
  const PieceRow({
    required this.name,
    required this.isOpen,
    required this.hasActions,
    required this.onPressed,
    required this.onDotsPressed,
    required this.onRename,
    required this.onDelete,
    super.key,
  });

  /// With the line below it, and without Rename and Delete.
  static const height = 55.0;

  final String name;

  /// Whether it is the piece on the main screen.
  final bool isOpen;

  /// Whether Rename and Delete are shown.
  final bool hasActions;
  final VoidCallback? onPressed;
  final VoidCallback onDotsPressed;
  final VoidCallback onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: height,
          decoration: BoxDecoration(
            color: isOpen ? AppColors.selected : null,
            border: const Border(bottom: BorderSide(color: AppColors.selected)),
          ),
          child: Row(
            children: [
              Container(width: 3, color: isOpen ? Accent.of(context) : null),
              Expanded(
                child: Pressable(
                  label: name,
                  isSelected: isOpen,
                  onPressed: onPressed,
                  child: Container(
                    height: double.infinity,
                    padding: const EdgeInsets.only(left: 13),
                    alignment: Alignment.centerLeft,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: isOpen ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: AppIcons.more,
                label: 'Rename or delete $name',
                size: const Size.square(48),
                onPressed: onDotsPressed,
              ),
            ],
          ),
        ),
        if (hasActions) _Actions(onRename: onRename, onDelete: onDelete),
      ],
    );
  }
}

class _Actions extends StatefulWidget {
  const _Actions({required this.onRename, required this.onDelete});

  final VoidCallback onRename;
  final VoidCallback? onDelete;

  @override
  State<_Actions> createState() => _ActionsState();
}

class _ActionsState extends State<_Actions> {
  @override
  void initState() {
    super.initState();
    // Below the last row that can be seen, they would open out of sight.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 49,
      decoration: const BoxDecoration(
        color: AppColors.selected,
        border: Border(bottom: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: TextButton(label: 'Rename', onPressed: widget.onRename),
          ),
          Container(width: 1, color: AppColors.lines),
          Expanded(
            child: TextButton(label: 'Delete', onPressed: widget.onDelete),
          ),
        ],
      ),
    );
  }
}
