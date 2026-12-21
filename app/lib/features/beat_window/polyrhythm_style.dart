import 'package:flutter/widgets.dart';

import '../../data/piece.dart';
import '../../engine/engine.dart';
import '../../shared/theme.dart';
import 'beat_info.dart';
import 'heard.dart';
import 'polyrhythm_cycle.dart';

/// The ratio, and a row of cells for each side of it, on a grid that fits both.
class PolyrhythmStyle extends StatelessWidget {
  const PolyrhythmStyle(this.section, {super.key});

  static const _titleSize = 40.0;
  static const _cellHeight = 72.0;
  static const _betweenRows = 18.0;

  final Section section;

  @override
  Widget build(BuildContext context) {
    final accent = Accent.of(context);
    return HeardBuilder(
      section: section,
      builder: (context, heard) {
        final ratio = heard.section.polyrhythm;
        return StyleLayout(
          section: section,
          bpm: heard.bpm,
          picture: Column(
            spacing: StyleLayout.gap,
            children: [
              if (ratio != null)
                Text(
                  ratio.ratio,
                  style: AppText.strong.copyWith(
                    fontSize: _titleSize,
                    height: 1,
                  ),
                ),
              SizedBox(
                width: double.infinity,
                height: _cellHeight * 2 + _betweenRows,
                child: CustomPaint(
                  painter: _GridPainter(
                    PolyrhythmCycle(heard),
                    accent: accent,
                    cellHeight: _cellHeight,
                    betweenRows: _betweenRows,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(
    this.cycle, {
    required this.accent,
    required this.cellHeight,
    required this.betweenRows,
  });

  static const _secondary = Color(0xFF8B9199);
  static const _gap = 4.0;

  /// Past this many cells, the gaps get narrower.
  static const _crowded = 24;
  static const _crowdedGap = 1.0;

  final PolyrhythmCycle cycle;
  final Color accent;
  final double cellHeight;
  final double betweenRows;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = _columns;
    if (columns == 0) return;
    final gap = columns > _crowded ? _crowdedGap : _gap;
    final width = (size.width - gap * (columns - 1)) / columns;
    final heardColumn = switch (cycle.heardAt) {
      final at? => (at * columns).round(),
      null => null,
    };
    final rows = [(cycle.main, accent), (cycle.secondary, _secondary)];
    for (final (row, (pulses, color)) in rows.indexed) {
      final hits = {for (final pulse in pulses) _columnOf(pulse, columns)};
      final top = row * (cellHeight + betweenRows);
      for (var column = 0; column < columns; column++) {
        final isHit = hits.contains(column);
        final cellColor = !isHit
            ? AppColors.selected
            : column == heardColumn
            ? AppColors.white
            : color;
        canvas.drawRect(
          Rect.fromLTWH(column * (width + gap), top, width, cellHeight),
          Paint()..color = cellColor,
        );
      }
    }
  }

  /// A grid fine enough for every click of both sides.
  int get _columns {
    final main = cycle.main.length;
    final secondary = cycle.secondary.length;
    if (main == 0 || secondary == 0) return 0;
    return main * secondary ~/ main.gcd(secondary);
  }

  int _columnOf(double position, int columns) =>
      (position / cycle.length * columns).round();

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.cycle.heardAt != cycle.heardAt ||
      old.cycle.length != cycle.length ||
      old.cycle.main.length != cycle.main.length ||
      old.cycle.secondary.length != cycle.secondary.length ||
      old.accent != accent;
}
