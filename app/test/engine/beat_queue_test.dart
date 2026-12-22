import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/engine/beat_queue.dart';

import '../support/fake_engine.dart';

void main() {
  final first = beatAt(1000, note: 0);
  final second = beatAt(2000, note: 1);

  test('a beat waits until it is heard, and stays until the next one', () {
    final queue = BeatQueue()
      ..add(first)
      ..add(second);
    expect(queue.at(999), isNull);
    expect(queue.at(1000), first);
    expect(queue.at(1999), first);
    expect(queue.at(2000), second);
    expect(queue.at(9000), second);
  });

  test('after a hold-up, only the latest beat is shown', () {
    final queue = BeatQueue()
      ..add(first)
      ..add(second);
    expect(queue.at(5000), second);
  });

  test('nothing is left after clearing', () {
    final queue = BeatQueue()
      ..add(first)
      ..add(second);
    queue
      ..at(1000)
      ..clear();
    expect(queue.at(5000), isNull);
  });

  test(
    'a start forgets the beats heard before it, and keeps those to come',
    () {
      final queue = BeatQueue()
        ..add(first)
        ..add(second);
      expect(queue.at(1500), first);
      queue.startAt(1500);
      expect(queue.at(1500), isNull);
      expect(queue.at(2000), second);
    },
  );
}
