import 'dart:ui';

final _token = RegExp(r'[a-zA-Z]|-?\d*\.?\d+');

/// The path that this SVG path text describes. For the icons and notes of the designs, so it knows
/// the commands m, l, h, v, c, a and z only. Numbers have to be apart from each other.
Path parseSvgPath(String text) => _SvgPathReader(text).read();

class _SvgPathReader {
  _SvgPathReader(String text)
    : _tokens = _token.allMatches(text).map((match) => match[0]!).toList();

  final List<String> _tokens;
  final _path = Path();
  var _next = 0;
  var _at = Offset.zero;
  var _start = Offset.zero;

  Path read() {
    var command = '';
    while (_next < _tokens.length) {
      if (double.tryParse(_tokens[_next]) == null) {
        command = _tokens[_next++];
      } else if (command.toLowerCase() == 'm') {
        // More points after a move are lines.
        command = command == 'm' ? 'l' : 'L';
      }
      _draw(command);
    }
    return _path;
  }

  void _draw(String command) {
    final name = command.toLowerCase();
    final origin = command == name ? _at : Offset.zero;
    switch (name) {
      case 'm':
        _start = _at = origin + _point();
        _path.moveTo(_at.dx, _at.dy);
      case 'l':
        _lineTo(origin + _point());
      case 'h':
        _lineTo(Offset(origin.dx + _number(), _at.dy));
      case 'v':
        _lineTo(Offset(_at.dx, origin.dy + _number()));
      case 'c':
        final [a, b, end] = [for (var i = 0; i < 3; i++) origin + _point()];
        _path.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);
        _at = end;
      case 'a':
        final radius = Radius.elliptical(_number(), _number());
        final rotation = _number();
        final isLarge = _number() != 0;
        final isClockwise = _number() != 0;
        _at = origin + _point();
        _path.arcToPoint(
          _at,
          radius: radius,
          rotation: rotation,
          largeArc: isLarge,
          clockwise: isClockwise,
        );
      case 'z':
        _path.close();
        _at = _start;
      default:
        throw FormatException('Not a known path command', command);
    }
  }

  void _lineTo(Offset end) {
    _path.lineTo(end.dx, end.dy);
    _at = end;
  }

  Offset _point() => Offset(_number(), _number());

  double _number() => double.parse(_tokens[_next++]);
}
