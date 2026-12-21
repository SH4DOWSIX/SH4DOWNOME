import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/section_range.dart';

void main() {
  SectionRange range(int from, int to, int step) =>
      SectionRange(from: from, to: to, step: step);

  test('going up, the new tempos rise from the one after the start', () {
    expect(range(43, 78, 5).newTempos, [48, 53, 58, 63, 68, 73, 78]);
  });

  test('going down, they fall', () {
    final falling = range(100, 85, 5);
    expect(falling.isFalling, isTrue);
    expect(falling.newTempos, [95, 90, 85]);
  });

  test('they stop before passing the end', () {
    expect(range(43, 80, 5).newTempos.last, 78);
    expect(range(100, 82, 5).newTempos.last, 85);
  });

  test('there are none when the end is too near', () {
    expect(range(43, 43, 5).newTempos, isEmpty);
    expect(range(43, 47, 5).newTempos, isEmpty);
    expect(range(43, 39, 5).newTempos, isEmpty);
  });

  test('one step can cover every tempo', () {
    expect(range(1, 300, 1).newTempos, hasLength(299));
    expect(range(1, 300, SectionRange.largestStep).newTempos, [300]);
  });

  test('it first offers seven sections, five apart, as in the design', () {
    final first = SectionRange.startingAt(43);
    expect((first.to, first.step), (78, 5));
    expect(first.newTempos, hasLength(7));
  });

  test('near the fastest tempo, it first offers to go down', () {
    final first = SectionRange.startingAt(280);
    expect(first.to, 245);
    expect(first.newTempos, hasLength(7));
  });
}
