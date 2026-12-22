import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';

/// Anything that can be pressed: with a mouse, a finger, the keyboard or a screen reader.
class Pressable extends StatefulWidget {
  const Pressable({
    required this.label,
    required this.onPressed,
    required this.child,
    this.isOn,
    this.isSelected,
    this.isChecked,
    this.onLongPressed,
    super.key,
  });

  /// What a screen reader says.
  final String label;

  /// Without it, it cannot be pressed.
  final VoidCallback? onPressed;

  /// For something else it does, which a plain press must not do by mistake. Also a right click,
  /// and the menu key or Shift+F10 on the keyboard.
  final VoidCallback? onLongPressed;

  /// For something that is switched on and off.
  final bool? isOn;

  /// For one of several choices.
  final bool? isSelected;

  /// For one of several that can each be chosen or not.
  final bool? isChecked;
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  static const _focusLineWidth = 2.0;

  var _showFocus = false;

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed;
    final onLongPressed = onPressed == null ? null : widget.onLongPressed;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      toggled: widget.isOn,
      selected: widget.isSelected,
      checked: widget.isChecked,
      label: widget.label,
      onTap: onPressed,
      onLongPress: onLongPressed,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: onPressed != null,
        mouseCursor: onPressed == null
            ? MouseCursor.defer
            : SystemMouseCursors.click,
        onShowFocusHighlight: (show) => setState(() => _showFocus = show),
        shortcuts: onLongPressed == null ? null : _longPressKeys,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => onPressed?.call(),
          ),
          _LongPressIntent: CallbackAction<_LongPressIntent>(
            onInvoke: (_) => onLongPressed?.call(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          onLongPress: onLongPressed,
          onSecondaryTap: onLongPressed,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: _showFocus
                  ? Border.all(color: AppColors.light, width: _focusLineWidth)
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

const _longPressKeys = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.contextMenu): _LongPressIntent(),
  SingleActivator(LogicalKeyboardKey.f10, shift: true): _LongPressIntent(),
};

class _LongPressIntent extends Intent {
  const _LongPressIntent();
}

/// Pale, for something that cannot be pressed now.
class Disabled extends StatelessWidget {
  const Disabled({required this.isDisabled, required this.child, super.key});

  static const _opacity = 0.35;

  final bool isDisabled;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Opacity(opacity: isDisabled ? _opacity : 1, child: child);
}
