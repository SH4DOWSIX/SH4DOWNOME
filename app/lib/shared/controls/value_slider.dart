import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';

/// Drag to choose a whole number. The arrow keys work too.
class ValueSlider extends StatefulWidget {
  const ValueSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.unit,
    super.key,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  /// What a screen reader says after the value, such as ms.
  final String? unit;

  @override
  State<ValueSlider> createState() => _ValueSliderState();
}

class _ValueSliderState extends State<ValueSlider> {
  static const _height = 36.0;

  var _showFocus = false;

  void _changeTo(int value) {
    final possible = value.clamp(widget.min, widget.max);
    if (possible != widget.value) widget.onChanged(possible);
  }

  void _follow(Offset at) {
    final room = context.size!.width - _SliderPainter.thumb.width;
    final share = (at.dx - _SliderPainter.thumb.width / 2) / room;
    final range = widget.max - widget.min;
    _changeTo(widget.min + (share.clamp(0, 1) * range).round());
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final unit = widget.unit == null ? '' : ' ${widget.unit}';
    return Semantics(
      slider: true,
      label: widget.label,
      value: '$value$unit',
      increasedValue: '${(value + 1).clamp(widget.min, widget.max)}$unit',
      decreasedValue: '${(value - 1).clamp(widget.min, widget.max)}$unit',
      onIncrease: () => _changeTo(value + 1),
      onDecrease: () => _changeTo(value - 1),
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (show) => setState(() => _showFocus = show),
        shortcuts: stepShortcuts,
        actions: {
          StepIntent: CallbackAction<StepIntent>(
            onInvoke: (step) => _changeTo(value + step.by),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _follow(details.localPosition),
          onHorizontalDragUpdate: (details) => _follow(details.localPosition),
          child: CustomPaint(
            size: const Size(double.infinity, _height),
            painter: _SliderPainter(
              share: (value - widget.min) / (widget.max - widget.min),
              showFocus: _showFocus,
            ),
          ),
        ),
      ),
    );
  }
}

/// The arrow keys, for anything that holds a number.
const stepShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.arrowLeft): StepIntent(-1),
  SingleActivator(LogicalKeyboardKey.arrowRight): StepIntent(1),
};

class StepIntent extends Intent {
  const StepIntent(this.by);

  final int by;
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter({required this.share, required this.showFocus});

  static const thumb = Size(14, 22);
  static const _thumbCorner = Radius.circular(2);
  static const _lineHeight = 2.0;
  static const _focusLineWidth = 2.0;

  /// From 0 to 1.
  final double share;
  final bool showFocus;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    void line(double from, double to, Color color) => canvas.drawRect(
      Rect.fromLTRB(
        from,
        middle - _lineHeight / 2,
        to,
        middle + _lineHeight / 2,
      ),
      Paint()..color = color,
    );
    line(0, size.width * share, AppColors.light);
    line(size.width * share, size.width, AppColors.outline);

    final center = thumb.width / 2 + share * (size.width - thumb.width);
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center, middle),
        width: thumb.width,
        height: thumb.height,
      ),
      _thumbCorner,
    );
    canvas.drawRRect(box, Paint()..color = AppColors.light);
    if (showFocus) {
      canvas.drawRRect(
        box.inflate(_focusLineWidth * 1.5),
        Paint()
          ..color = AppColors.light
          ..style = PaintingStyle.stroke
          ..strokeWidth = _focusLineWidth,
      );
    }
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.share != share || old.showFocus != showFocus;
}
