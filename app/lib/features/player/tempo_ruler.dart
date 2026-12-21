import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../engine/engine.dart';
import '../../shared/controls/value_slider.dart';
import '../../shared/playhead_builder.dart';
import '../../shared/theme.dart';

/// Drag it to change the tempo. The mouse wheel and the arrow keys change it by one.
class TempoRuler extends ConsumerWidget {
  const TempoRuler({super.key});

  static const height = 48.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bpm = ref.watch(pieceProvider.select((piece) => piece.section.bpm));
    final onChanged = ref.read(pieceProvider.notifier).changeTempo;
    final hasTrainerTempo = ref.watch(
      statusProvider.select((status) => status.value?.hasTrainerTempo ?? false),
    );
    if (!hasTrainerTempo) {
      return _Ruler(bpm: bpm, onChanged: onChanged);
    }
    return PlayheadBuilder(
      builder: (_, playhead) =>
          _Ruler(bpm: playhead?.beat.bpm ?? bpm, onChanged: onChanged),
    );
  }
}

class _Ruler extends StatefulWidget {
  const _Ruler({required this.bpm, required this.onChanged});

  final int bpm;
  final ValueChanged<int> onChanged;

  @override
  State<_Ruler> createState() => _RulerState();
}

class _RulerState extends State<_Ruler> {
  var _showFocus = false;

  /// Where the ruler is while it is dragged, also between two tempos.
  double? _dragged;

  void _drag(double by) {
    final before = _dragged ?? widget.bpm.toDouble();
    final now = (before - by / _RulerPainter.widthPerBpm).clamp(
      Engine.slowestTempo.toDouble(),
      Engine.fastestTempo.toDouble(),
    );
    setState(() => _dragged = now);
    if (now.round() != before.round()) widget.onChanged(now.round());
  }

  void _letGo() => setState(() => _dragged = null);

  void _scroll(PointerSignalEvent signal) {
    if (signal is! PointerScrollEvent) return;
    final steps = signal.scrollDelta.dy.sign.toInt();
    if (steps != 0) widget.onChanged(widget.bpm - steps);
  }

  @override
  Widget build(BuildContext context) {
    final bpm = widget.bpm;
    return Semantics(
      slider: true,
      label: 'Tempo',
      value: '$bpm',
      increasedValue: '${bpm + 1}',
      decreasedValue: '${bpm - 1}',
      onIncrease: () => widget.onChanged(bpm + 1),
      onDecrease: () => widget.onChanged(bpm - 1),
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.resizeLeftRight,
        onShowFocusHighlight: (show) => setState(() => _showFocus = show),
        shortcuts: stepShortcuts,
        actions: {
          StepIntent: CallbackAction<StepIntent>(
            onInvoke: (step) => widget.onChanged(bpm + step.by),
          ),
        },
        child: Listener(
          onPointerSignal: _scroll,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragUpdate: (details) => _drag(details.delta.dx),
            onHorizontalDragEnd: (_) => _letGo(),
            onHorizontalDragCancel: _letGo,
            child: Container(
              height: TempoRuler.height,
              decoration: BoxDecoration(
                border: Border.symmetric(
                  horizontal: BorderSide(
                    color: _showFocus ? AppColors.light : AppColors.lines,
                  ),
                ),
              ),
              child: ClipRect(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _RulerPainter(
                    _dragged ?? bpm.toDouble(),
                    Accent.of(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter(this.tempo, this.accent);

  static const widthPerBpm = 8.0;
  static const _lineColor = Color(0xFF5A6068);
  static const _lineLength = 12.0;
  static const _longLineEvery = 10;
  static const _longLineLength = 22.0;
  static const _numberTop = 25.0;

  /// How far from the middle a number starts to fade, and where it is gone.
  static const _fadeStart = 28.0;
  static const _fadeEnd = 14.0;

  /// In the middle.
  final double tempo;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    // On whole pixels, so that the lines stay sharp.
    void line(double x, double width, double length, Color color) =>
        canvas.drawRect(
          Rect.fromLTWH((x - width / 2).floorToDouble(), 0, width, length),
          Paint()..color = color,
        );

    for (var bpm = 0; bpm <= Engine.fastestTempo; bpm++) {
      final x = middle + (bpm - tempo) * widthPerBpm;
      // A number is wider than its line.
      if (x < -_fadeEnd || x > size.width + _fadeEnd) continue;
      if (bpm % _longLineEvery == 0) {
        line(x, 2, _longLineLength, AppColors.light);
        if (bpm > 0) _paintNumber(canvas, bpm, x, (x - middle).abs());
      } else {
        line(x, 1, _lineLength, _lineColor);
      }
    }
    line(middle, 2, size.height, accent);
  }

  /// The line in the middle never runs through a number. The dial shows that tempo already.
  void _paintNumber(Canvas canvas, int bpm, double x, double fromMiddle) {
    final opacity = ((fromMiddle - _fadeEnd) / (_fadeStart - _fadeEnd)).clamp(
      0.0,
      1.0,
    );
    if (opacity == 0) return;
    final number = TextPainter(
      text: TextSpan(
        text: '$bpm',
        style: AppText.normal
            .merge(AppText.quiet)
            .copyWith(color: AppColors.quietText.withValues(alpha: opacity)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number
      ..paint(canvas, Offset(x - number.width / 2, _numberTop))
      ..dispose();
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.tempo != tempo || old.accent != accent;
}
