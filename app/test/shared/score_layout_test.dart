import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart';
import 'package:sh4downome/shared/notation/score_layout.dart';

import '../support/fake_engine.dart';
import '../support/real_engine.dart';

void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  ScoreLayout layout(List<Note> notes, {int beats = 4, double width = 358}) {
    final bar = music.barOf(
      sectionWith(beats: beats).copyWith(notes: notes, isCustom: true),
    );
    return ScoreLayout(
      notes,
      positions: [for (final note in bar.notes) note.position],
      length: bar.length,
      beatsInBar: beats,
      width: width,
    );
  }

  List<int?> beatsOf(ScoreLayout layout) => [
    for (final line in layout.lines)
      for (final note in line.notes) note.beat,
  ];

  test('each beat is beamed on its own, and counted', () {
    final score = layout([
      ...equalNotes(2, NoteValue.eighth),
      written(NoteValue.eighth, isDotted: true),
      written(NoteValue.sixteenth),
    ]);
    final line = score.lines.single;
    expect(line.groups, [
      [0, 1],
      [2, 3],
    ]);
    expect(beatsOf(score), [1, null, 2, null]);
    expect(line.hasTimeSignature, isTrue);
  });

  group('with a beat of an eighth or shorter in simple time', () {
    List<List<int>> groupsIn(int top, int bottom, List<Note> notes) {
      final beats = music.beatsInBar(top, bottom);
      final section = sectionWith(beats: top).copyWith(
        timeBottom: bottom,
        accents: [true, for (var beat = 1; beat < beats; beat++) false],
        notes: notes,
        isCustom: true,
      );
      final bar = music.barOf(section);
      return ScoreLayout(
        notes,
        positions: [for (final note in bar.notes) note.position],
        length: bar.length,
        beatsInBar: beats,
        beams: beamsOf(top, bottom, beats),
        width: 900,
      ).lines.expand((line) => line.groups).toList();
    }

    test('beams take in two beats, and three at the end of an odd bar', () {
      expect(groupsIn(7, 8, equalNotes(7, NoteValue.eighth)), [
        [0, 1],
        [2, 3],
        [4, 5, 6],
      ]);
      expect(groupsIn(4, 8, equalNotes(8, NoteValue.sixteenth)), [
        [0, 1, 2, 3],
        [4, 5, 6, 7],
      ]);
      expect(groupsIn(5, 16, equalNotes(5, NoteValue.sixteenth)), [
        [0, 1],
        [2, 3, 4],
      ]);
    });

    test('a bar of three beats or fewer is one beam', () {
      expect(groupsIn(3, 8, equalNotes(3, NoteValue.eighth)), [
        [0, 1, 2],
      ]);
      expect(groupsIn(2, 8, equalNotes(2, NoteValue.eighth)), [
        [0, 1],
      ]);
    });

    test('compound time and longer beats are beamed by the beat', () {
      expect(groupsIn(6, 8, equalNotes(6, NoteValue.eighth)), [
        [0, 1, 2],
        [3, 4, 5],
      ]);
      expect(groupsIn(2, 2, equalNotes(8, NoteValue.eighth)), [
        [0, 1, 2, 3],
        [4, 5, 6, 7],
      ]);
    });

    test('each bar starts its beams again', () {
      expect(groupsIn(3, 8, equalNotes(6, NoteValue.eighth)), [
        [0, 1, 2],
        [3, 4, 5],
      ]);
    });
  });

  test('a tuplet is a group of its own, which ends when it is full', () {
    final score = layout([
      written(NoteValue.eighth),
      ...equalNotes(6, NoteValue.eighth, tuplet: 3),
      ...equalNotes(5, NoteValue.sixteenth, tuplet: 5),
    ]);
    expect(score.lines.expand((line) => line.groups), [
      [0],
      [1, 2, 3],
      [4, 5, 6],
      [7, 8, 9, 10, 11],
    ]);
  });

  test('a quarter-note triplet lasts two beats', () {
    final score = layout(equalNotes(6, NoteValue.quarter, tuplet: 3));
    expect(score.lines.expand((line) => line.groups), [
      [0, 1, 2],
      [3, 4, 5],
    ]);
  });

  test('each bar after the first starts with a barline, with room for it', () {
    final quarters = equalNotes(5, NoteValue.quarter);
    final line = layout(quarters).lines.single;
    expect(line.barlines, hasLength(1));
    final [_, _, _, fourth, fifth] = line.notes;
    expect(fifth.left - (fourth.left + fourth.width), 14);
    expect(line.barlines.single, greaterThan(fourth.left + fourth.width));
    expect(beatsOf(layout(quarters)), [1, 2, 3, 4, 1]);
  });

  test('whole bars end with a barline, before the cursor', () {
    final line = layout(equalNotes(4, NoteValue.quarter)).lines.single;
    final last = line.notes.last;
    expect(line.barlines.single, greaterThan(last.left + last.width));
    expect(line.cursor, greaterThan(line.barlines.single));

    final unfinished = layout(equalNotes(3, NoteValue.quarter)).lines.single;
    expect(unfinished.barlines, isEmpty);
  });

  test('lines wrap at whole beats, and all but the last are stretched', () {
    final score = layout(equalNotes(40, NoteValue.sixteenth));
    expect(score.lines.length, greaterThan(1));
    for (final line in score.lines) {
      // No beat is split over two lines.
      expect(line.notes.length % 4, 0);
      expect(line.notes.last.left + line.notes.last.width, lessThan(358 - 7));
    }
    final first = score.lines.first;
    final last = score.lines.last;
    expect(first.notes.first.left, 30);
    expect(last.notes.first.left, 4);
    expect(first.notes.first.width, greaterThan(29));
    expect(last.notes.first.width, 29);
    expect(first.cursor, isNull);
    expect(last.cursor, isNotNull);
  });

  test('a line that ends where a bar starts ends with a barline', () {
    final score = layout(equalNotes(16, NoteValue.eighth), width: 330);
    final [first, second, ...] = score.lines;
    expect(second.notes.first.beat, 1);
    expect(first.barlines.last, greaterThan(first.notes.last.left));
  });

  test('a bar that starts after short notes is counted', () {
    final score = layout([
      written(NoteValue.whole),
      written(NoteValue.half),
      written(NoteValue.quarter),
      written(NoteValue.eighth),
      written(NoteValue.sixtyFourth),
      written(NoteValue.sixtyFourth, stroke: Stroke.rest),
      written(NoteValue.sixteenth, isDotted: true),
      written(NoteValue.eighth),
    ]);
    expect(beatsOf(score), [1, 1, 3, 4, null, null, null, 1]);
  });

  test('a note with a flag of its own leaves room for it', () {
    final line = layout([
      written(NoteValue.sixtyFourth),
      written(NoteValue.sixtyFourth, stroke: Stroke.rest),
      written(NoteValue.thirtySecond),
      written(NoteValue.thirtySecond),
    ]).lines.single;
    expect([for (final note in line.notes) note.width], [32, 22, 25, 25]);
  });

  test('without notes, there is a line for the time signature and cursor', () {
    final score = ScoreLayout(
      const [],
      positions: const [],
      length: 0,
      beatsInBar: 4,
      width: 358,
    );
    final line = score.lines.single;
    expect(line.hasTimeSignature, isTrue);
    expect(line.notes, isEmpty);
    expect(line.cursor, 34);
  });
}
