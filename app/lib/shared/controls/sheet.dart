import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'buttons.dart';

/// A screen that opens over another one, with its name at the top.
class Sheet extends StatelessWidget {
  const Sheet({
    required this.title,
    required this.onClose,
    required this.child,
    this.onDone,
    super.key,
  });

  /// With the line below it.
  static const _headerHeight = 53.0;

  final String title;
  final VoidCallback onClose;

  /// Without it, there is no Done button.
  final VoidCallback? onDone;

  /// Fills the rest. [SheetContent] keeps the usual distance from the edges.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onDone = this.onDone;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: FocusScope(
        autofocus: true,
        child: ColoredBox(
          color: AppColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: _headerHeight,
                padding: const EdgeInsets.only(left: 4, right: 16),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.lines)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: AppIcons.close,
                      label: 'Close',
                      iconSize: 20,
                      onPressed: onClose,
                    ),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.strong.copyWith(fontSize: 20),
                        ),
                      ),
                    ),
                    if (onDone != null) _DoneButton(onPressed: onDone),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// What is in a sheet. It scrolls when there is too much.
class SheetContent extends StatelessWidget {
  const SheetContent({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    child: child,
  );
}

class _DoneButton extends StatelessWidget {
  const _DoneButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        height: 36,
        child: TextButton(
          label: 'Done',
          color: AppColors.light,
          textColor: AppColors.background,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          onPressed: onPressed,
        ),
      ),
    );
  }
}
