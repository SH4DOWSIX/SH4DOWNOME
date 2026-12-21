import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/engine/rust_engine.dart';

/// Made by `cargo build --package sh4downome-bridge`. `cargo xtask check` does that first.
const _library = '../engine/target/debug/sh4downome_bridge.dll';

/// The real engine, played silently. Works with or without a sound card.
void main() {
  test('commands reach the engine, and beats and status come back', () async {
    final engine = await RustEngine.load(library: _library);
    engine.open(bpm: 300, beatsPerBar: 3, volumePercent: 0);

    final status = <Status>[];
    final watching = engine.watchStatus().listen(status.add);
    final firstBeats = engine.watchBeats().take(5).toList();
    final startedAt = engine.nowUs();
    engine.start();

    final beats = await firstBeats;
    expect(beats.map((beat) => beat.note), [0, 1, 2, 0, 1]);
    expect(beats.first.stroke, Stroke.accent);
    expect(beats.first.heardAtUs, greaterThan(startedAt));
    for (final (index, beat) in beats.indexed.skip(1)) {
      expect(beat.heardAtUs, greaterThan(beats[index - 1].heardAtUs));
    }

    engine
      ..changeTempo(90)
      ..stop();
    await expectLater(
      engine.watchStatus(),
      emitsThrough(
        isA<Status>()
            .having((status) => status.bpm, 'bpm', 90)
            .having((status) => status.isPlaying, 'isPlaying', isFalse),
      ),
    );
    expect(status.any((status) => status.isPlaying), isTrue);

    await engine.close();
    await watching.cancel();
  });
}
