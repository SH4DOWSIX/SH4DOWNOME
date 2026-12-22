import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart';
import 'package:sh4downome/shared/dial/dial_marks.dart';
import 'package:sh4downome/shared/playhead.dart';

import '../support/fake_engine.dart';
import '../support/real_engine.dart';

const _beatUs = 500000; // At 120 BPM.

Future<void> main() async {
  final engine = await loadRealEngine();
  DialMarks marksOf(Section section) =>
      DialMarks(section, engine.barOf(section));

  Section custom(List<Note> notes) => Section(
    label: '',
    bpm: 120,
    timeTop: 4,
    timeBottom: 4,
    accents: const [true, false, false, false],
    notes: notes,
    isCustom: true,
  );

  group('the dial', () {
    test('has one part for each beat, and one for each started beat', () {
      expect(marksOf(dialSamples[1].section).beats, 2, reason: '6/8');
      expect(marksOf(dialSamples[5].section).beats, 8, reason: 'long pattern');
      final short = marksOf(custom(equalNotes(5, NoteValue.eighth)));
      expect(short.beats, 3);
      expect(short.beatStart(2), closeTo(.8, 1e-9));
      expect(short.beatStart(3), 1);
    });

    test('shows accents on its ring, except for custom patterns', () {
      final marks = marksOf(dialSamples[2].section);
      expect(
        [for (var beat = 0; beat < 5; beat++) marks.isBeatAccented(beat)],
        [true, false, false, true, false],
      );
      expect(marksOf(dialSamples[4].section).isBeatAccented(0), isFalse);
    });

    test('has graduations that every note falls in with', () {
      // 64 places, of which 16 have a note.
      expect(marksOf(sixteenths).graduations, hasLength(64 - 16));
      expect(marksOf(sixteenths).graduations.first, 1 / 64);
      // Eighth triplets in 5/4: 12 places in each beat.
      expect(marksOf(dialSamples[2].section).graduations, hasLength(60 - 15));
      for (final sample in dialSamples.skip(4)) {
        expect(marksOf(sample.section).graduations, isEmpty);
      }
    });
  });

  Playhead playhead(Section section, Beat heard, {int afterUs = 0}) =>
      Playhead.at(
        heard.heardAtUs + afterUs,
        heard: heard,
        section: section,
        bar: engine.barOf(section),
      );

  test('the lit beat follows the note that is heard', () {
    final at = playhead(sixteenths, beatAt(0, note: 7));
    expect((at.beatOfBar, at.note), (1, 7));
  });

  test('beats go on during a long note, until the bar ends', () {
    final long = custom([written(NoteValue.half), written(NoteValue.quarter)]);
    int beatAfter(int us) =>
        playhead(long, beatAt(0, note: 0), afterUs: us).beatOfBar;
    expect(beatAfter(_beatUs - 1000), 0);
    expect(beatAfter(_beatUs + 1000), 1);
    expect(beatAfter(9 * _beatUs), 2);
  });

  test('of each kind of polyrhythm click, the one heard last is lit', () {
    final section = dialSamples[6].section;
    final marks = marksOf(section);
    for (final pulses in [marks.bar.mainPulses, marks.bar.secondaryPulses]) {
      expect(pulses.first, 0, reason: 'both start the bar');
      for (final (note, now) in marks.bar.notes.indexed) {
        final heard = marks.heardPulse(pulses, note)!;
        expect(pulses[heard], lessThanOrEqualTo(now.position + 1e-6));
        final next = pulses.elementAtOrNull(heard + 1);
        if (next != null) expect(next, greaterThan(now.position + 1e-6));
      }
    }
    expect(marks.heardPulse(marks.bar.mainPulses, 99), isNull);
  });

  test('beats go on between the clicks of a polyrhythm', () {
    final section = dialSamples[6].section;
    final positions = engine.barOf(section).notes.map((note) => note.position);
    final last = positions.length - 1;
    expect(positions.last, closeTo(3.2, .001));
    expect(playhead(section, beatAt(0, note: last)).beatOfBar, 3);
  });

  test('the count-in goes round once, beat by beat', () {
    final beats = [
      for (var beat = 0; beat < 4; beat++)
        playhead(sixteenths, beatAt(0, note: beat, isCountIn: true)),
    ];
    expect(beats.map((at) => at.beatOfBar), [0, 1, 2, 3]);
    expect(beats.map((at) => at.note), [0, 4, 8, 12]);
  });
}
