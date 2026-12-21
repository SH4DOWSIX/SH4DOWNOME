import 'package:flutter/widgets.dart';

import '../svg_path.dart';

/// The line icons of the designs, drawn in a square of 24 by 24.
enum AppIcons {
  up('M6 15l6 -6 6 6'),
  down('M6 9l6 6 6 -6'),
  plus('M12 5v14M5 12h14'),
  minus('M5 12h14'),

  /// Opens another screen.
  next('M9 6l6 6-6 6'),
  close('M6 6l12 12M18 6L6 18'),
  settings(
    'M4 7h9M17 7h3M4 17h3M11 17h9'
    'M13 7a2 2 0 1 1 4 0a2 2 0 1 1 -4 0'
    'M7 17a2 2 0 1 1 4 0a2 2 0 1 1 -4 0',
  ),
  addSection('M4 6h16M4 11h9M4 16h6M17 13v7M13.5 16.5h7'),
  addSectionRange('M4 6h16M4 11h16M4 16h6M15 14v6M12 17h6M20 14v6'),
  removeSection('M4 6h16M4 11h16M4 16h7M14.5 17h6'),
  search('M5 11a6 6 0 1 1 12 0a6 6 0 1 1 -12 0M16 16l4 4'),
  more('M5 12h.1M12 12h.1M19 12h.1', lineWidth: 3),
  volume('M4 10v4h4l5 4V6l-5 4zM16.5 9a4 4 0 0 1 0 6'),
  undo('M9 6L4 11l5 5M4 11h11a4 4 0 0 1 0 8h-3'),

  /// In a check box.
  check('M5 12.5l4.5 4.5L19 7.5', lineWidth: 3),

  /// The Beat Window in the narrow layout.
  fullScreen('M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5'),

  /// The Beat Window in the wide layout.
  window(
    'M5 5h14a2 2 0 0 1 2 2v10a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-10'
    'a2 2 0 0 1 2 -2zM3 9h18',
  );

  const AppIcons(this._svg, {this.lineWidth = 1.8});

  static final _paths = <AppIcons, Path>{};

  final String _svg;
  final double lineWidth;

  Path get path => _paths[this] ??= parseSvgPath(_svg);
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {this.size = 22, this.color, super.key});

  final AppIcons icon;
  final double size;

  /// The colour of the text around it, unless given.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _IconPainter(
        icon,
        color ?? DefaultTextStyle.of(context).style.color!,
      ),
    );
  }
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color);

  static const _drawnSize = 24.0;

  final AppIcons icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / _drawnSize)
      ..drawPath(
        icon.path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = icon.lineWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon != icon || old.color != color;
}
