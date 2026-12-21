import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'buttons.dart';

/// Opens a [Dialog] above everything else. Escape, or pressing next to it, closes it.
Future<T?> openDialog<T>(BuildContext context, WidgetBuilder builder) =>
    showGeneralDialog<T>(
      context: context,
      pageBuilder: (context, _, _) => builder(context),
      barrierDismissible: true,
      barrierLabel: 'Cancel',
      barrierColor: AppColors.behindDialog,
      transitionDuration: Duration.zero,
    );

/// A question in the middle of the window, with Cancel and one other answer.
class Dialog extends StatelessWidget {
  const Dialog({
    required this.title,
    required this.action,
    required this.onAction,
    required this.child,
    this.isDangerous = false,
    super.key,
  });

  static const _width = 340.0;
  static const _buttonHeight = 52.0;

  /// A bit above the middle.
  static const _place = Alignment(0, -.35);

  final String title;

  /// The word on the button that does it.
  final String action;

  /// Without it, the button cannot be pressed.
  final VoidCallback? onAction;

  /// For something that cannot be undone.
  final bool isDangerous;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Stays above the keyboard of a phone.
      padding: const EdgeInsets.all(8) + MediaQuery.viewInsetsOf(context),
      child: Align(
        alignment: _place,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title,
          child: Container(
            width: _width,
            decoration: BoxDecoration(
              color: AppColors.background,
              border: Border.all(color: AppColors.outline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 14,
                      children: [
                        Text(
                          title,
                          style: AppText.strong.copyWith(fontSize: 20),
                        ),
                        child,
                      ],
                    ),
                  ),
                ),
                _buttons(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buttons(BuildContext context) => Container(
    height: _buttonHeight + 1,
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: AppColors.lines)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: TextButton(
            label: 'Cancel',
            fontSize: 18,
            onPressed: Navigator.of(context).pop,
          ),
        ),
        Expanded(
          child: TextButton(
            label: action,
            fontSize: 18,
            color: isDangerous ? Accent.startOf(context) : AppColors.light,
            textColor: isDangerous ? AppColors.white : AppColors.background,
            onPressed: onAction,
          ),
        ),
      ],
    ),
  );
}
