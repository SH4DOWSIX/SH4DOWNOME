import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'buttons.dart';
import 'pressable.dart';

/// A screen that opens over another one, with its name at the top. Escape and Android's back
/// gesture do what its X does.
class Sheet extends StatelessWidget {
  const Sheet({
    required this.title,
    required this.onClose,
    required this.child,
    this.onDone,
    this.doneLabel = 'Done',
    this.canBeDone = true,
    super.key,
  });

  /// With the line below it.
  static const _headerHeight = 53.0;

  final String title;
  final VoidCallback onClose;

  /// Without it, there is no Done button.
  final VoidCallback? onDone;

  /// The word on the Done button.
  final String doneLabel;

  /// Otherwise the Done button is there, but cannot be pressed.
  final bool canBeDone;

  /// Fills the rest. [SheetContent] keeps the usual distance from the edges.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onDone = this.onDone;
    final isCovered = CoveredSheet.of(context);
    return PopScope(
      canPop: isCovered,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !isCovered) onClose();
      },
      child: CallbackShortcuts(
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
                      if (onDone != null)
                        _DoneButton(
                          label: doneLabel,
                          onPressed: canBeDone ? onDone : null,
                        ),
                    ],
                  ),
                ),
                // Ends above the phone's keyboard, so that what is typed can be scrolled to.
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom,
                    ),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks sheets that another one covers, as the pattern editor covers Rhythm. Back is then for
/// the one on top.
class CoveredSheet extends InheritedWidget {
  const CoveredSheet({
    required this.isCovered,
    required super.child,
    super.key,
  });

  final bool isCovered;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CoveredSheet>()?.isCovered ??
      false;

  @override
  bool updateShouldNotify(CoveredSheet oldWidget) =>
      isCovered != oldWidget.isCovered;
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
  const _DoneButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Disabled(
      isDisabled: onPressed == null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          height: 36,
          child: TextButton(
            label: label,
            color: AppColors.light,
            textColor: AppColors.background,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}
