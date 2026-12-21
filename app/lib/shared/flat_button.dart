import 'package:flutter/widgets.dart';

import 'theme.dart';

/// A square-cornered button for mouse, touch, keyboard and screen readers.
class FlatButton extends StatefulWidget {
  const FlatButton({
    required this.label,
    required this.onPressed,
    this.semanticLabel,
    this.isOn,
    this.color,
    super.key,
  });

  final String label;

  /// Read aloud instead of [label], where that is a symbol.
  final String? semanticLabel;

  /// For a button that switches something on and off.
  final bool? isOn;
  final Color? color;
  final VoidCallback onPressed;

  @override
  State<FlatButton> createState() => _FlatButtonState();
}

class _FlatButtonState extends State<FlatButton> {
  static const _focusOutlineWidth = 2.0;

  var _showFocus = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: widget.isOn,
      label: widget.semanticLabel ?? widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (show) => setState(() => _showFocus = show),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onPressed(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.color,
              border: Border.all(
                color: _showFocus ? AppColors.light : AppColors.lines,
                width: _focusOutlineWidth,
              ),
            ),
            child: Text(widget.label, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }
}
