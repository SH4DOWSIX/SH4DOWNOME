import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/tap_tempo.dart';
import 'package:sh4downome/data/tempo_marking.dart';
import 'package:sh4downome/engine/engine.dart';

void main() {
  const second = Duration.microsecondsPerSecond;

  group('tap tempo', () {
    test('needs two taps', () {
      final taps = TapTempo();
      expect(taps.tap(5 * second), isNull);
      expect(taps.tap(5 * second + second ~/ 2), 120);
    });

    test('averages uneven taps', () {
      final taps = TapTempo()
        ..tap(0)
        ..tap(450000);
      expect(taps.tap(1000000), 120);
    });

    test('forgets the oldest taps', () {
      final taps = TapTempo();
      var time = 0;
      for (var tap = 0; tap < 9; tap++) {
        taps.tap(time += second);
      }
      int? bpm;
      for (var tap = 0; tap < 8; tap++) {
        bpm = taps.tap(time += second ~/ 2);
      }
      expect(bpm, 120);
    });

    test('starts again after a long gap', () {
      final taps = TapTempo()
        ..tap(0)
        ..tap(second);
      expect(taps.tap(4 * second), isNull);
      expect(taps.tap(4 * second + second ~/ 2), 120);
    });

    test('two taps at the same moment give no tempo', () {
      final taps = TapTempo()..tap(second);
      expect(taps.tap(second), isNull);
    });
  });

  test('every tempo has a name', () {
    for (var bpm = Engine.slowestTempo; bpm <= Engine.fastestTempo; bpm++) {
      expect(tempoMarking(bpm), isNotEmpty, reason: '$bpm BPM');
    }
    expect(tempoMarking(43), 'Largo');
    expect(tempoMarking(120), 'Moderato / Allegro');
    expect(tempoMarking(300), 'Speeeeed!');
  });
}
