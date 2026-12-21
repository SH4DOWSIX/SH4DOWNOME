import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/shared/controls/app_icon.dart';
import 'package:sh4downome/shared/notation/glyph.dart';
import 'package:sh4downome/shared/svg_path.dart';

void main() {
  test('lines are read from the last point or from the corner', () {
    for (final text in [
      'M2 3h4v5h-4z',
      'm2,3 4,0 0,5 -4,0z',
      'M2 3H6V8H2Z',
      'M2 3L6 3 6 8 2 8z',
    ]) {
      expect(
        parseSvgPath(text).getBounds(),
        const Rect.fromLTRB(2, 3, 6, 8),
        reason: text,
      );
    }
  });

  test('after closing, the next part starts where the last one did', () {
    final bounds = parseSvgPath('M10 10h5v5zm-3 0h1').getBounds();
    expect(bounds.left, 7);
  });

  test('a circle can be made of two arcs', () {
    final circle = parseSvgPath('M13 7a2 2 0 1 1 4 0a2 2 0 1 1 -4 0');
    expect(circle.contains(const Offset(15, 7)), isTrue);
    expect(circle.contains(const Offset(15, 5.1)), isTrue);
    expect(circle.contains(const Offset(15, 4.9)), isFalse);
  });

  test('an unknown command is not skipped silently', () {
    expect(() => parseSvgPath('M1 1q1 1 2 2'), throwsFormatException);
  });

  test('every icon and glyph can be read', () {
    const square = Rect.fromLTWH(0, 0, 24, 24);
    for (final icon in AppIcons.values) {
      final bounds = icon.path.getBounds();
      expect(square.expandToInclude(bounds), square, reason: icon.name);
    }
    for (final glyph in Glyph.values) {
      expect(
        glyph.path.getBounds().height,
        greaterThan(200),
        reason: glyph.name,
      );
    }
  });
}
