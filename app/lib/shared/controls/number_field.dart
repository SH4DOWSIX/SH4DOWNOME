import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'pressable.dart';

/// A number that can be tapped to type another one.
///
/// Enter, or going elsewhere, takes the new number. Escape leaves the old one.
class NumberField extends StatefulWidget {
  const NumberField({
    required this.value,
    required this.min,
    required this.max,
    required this.label,
    required this.onChanged,
    required this.style,
    this.unit,
    this.minDigits = 1,
    super.key,
  });

  final int value;
  final int min;
  final int max;

  /// What the number is, for a screen reader.
  final String label;

  /// Given a number from [min] to [max].
  final ValueChanged<int> onChanged;
  final TextStyle style;

  /// Shown small after the number.
  final String? unit;

  /// Written with zeros in front up to this many digits, as seconds are: 05.
  final int minDigits;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  var _isTyping = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _finish();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  String get _written => '${widget.value}'.padLeft(widget.minDigits, '0');

  void _type() {
    _text.value = TextEditingValue(
      text: '${widget.value}',
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: '${widget.value}'.length,
      ),
    );
    setState(() => _isTyping = true);
    _focus.requestFocus();
  }

  void _finish() {
    if (!_isTyping) return;
    setState(() => _isTyping = false);
    final typed = int.tryParse(_text.text);
    if (typed == null) return;
    final value = typed.clamp(widget.min, widget.max);
    if (value != widget.value) widget.onChanged(value);
  }

  void _cancel() => setState(() => _isTyping = false);

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    if (!_isTyping) {
      final unit = widget.unit;
      return Pressable(
        label:
            '${widget.label}: $_written${unit == null ? '' : ' $unit'}'
            ', type a value',
        onPressed: _type,
        child: Center(
          child: Text.rich(
            TextSpan(
              text: _written,
              children: [
                if (unit != null)
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
            style: style,
            maxLines: 1,
          ),
        ),
      );
    }
    return Semantics(
      label: widget.label,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
        child: Center(
          child: EditableText(
            controller: _text,
            focusNode: _focus,
            style: style,
            textAlign: TextAlign.center,
            cursorColor: Accent.of(context),
            backgroundCursorColor: AppColors.lines,
            selectionColor: AppColors.outline,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter('${widget.max}'.length),
            ],
            onEditingComplete: _focus.unfocus,
            onTapOutside: (_) => _focus.unfocus(),
          ),
        ),
      ),
    );
  }
}
