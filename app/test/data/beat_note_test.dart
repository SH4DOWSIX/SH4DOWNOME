import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/beat_note.dart';
import 'package:sh4downome/engine/engine.dart';

import '../support/real_engine.dart';

void main() {
  late final Engine engine;
  setUpAll(() async => engine = await loadRealEngine());

  test(
    'the beat note is the one the engine counts, in every time signature',
    () {
      for (final bottom in [2, 4, 8, 16]) {
        for (var top = 1; top <= 32; top++) {
          expect(
            beatNoteOf(engine, top, bottom),
            engine.subdivisionsIn(top, bottom).first.notes.single,
            reason: '$top/$bottom',
          );
        }
      }
    },
  );

  test('6/8 counts dotted quarters, and 2/2 halves', () {
    expect(
      beatNoteOf(engine, 6, 8),
      const Note(
        value: NoteValue.quarter,
        isDotted: true,
        stroke: Stroke.normal,
      ),
    );
    expect(
      beatNoteOf(engine, 2, 2),
      const Note(value: NoteValue.half, isDotted: false, stroke: Stroke.normal),
    );
  });
}
