import 'dart:async';

import 'package:sh4downome/engine/engine.dart';

/// Follows commands at once, and reports only the beats a test gives it.
class FakeEngine implements Engine {
  FakeEngine({bool isPlaying = false, int bpm = 120})
    : _status = Status(isPlaying: isPlaying, bpm: bpm, beatsPerBar: 4);

  final commands = <String>[];

  /// What [nowUs] gives.
  var time = 0;

  final _beats = StreamController<Beat>.broadcast();
  final _changes = StreamController<Status>.broadcast();
  Status _status;

  void report(Beat beat) => _beats.add(beat);

  void show(Status status) {
    _status = status;
    _changes.add(status);
  }

  void _change({bool? isPlaying, int? bpm}) => show(
    Status(
      isPlaying: isPlaying ?? _status.isPlaying,
      bpm: bpm ?? _status.bpm,
      beatsPerBar: _status.beatsPerBar,
      message: _status.message,
    ),
  );

  @override
  void start() {
    commands.add('start');
    _change(isPlaying: true);
  }

  @override
  void stop() {
    commands.add('stop');
    _change(isPlaying: false);
  }

  @override
  void changeTempo(int bpm) {
    commands.add('tempo $bpm');
    _change(bpm: bpm);
  }

  @override
  Stream<Beat> watchBeats() => _beats.stream;

  @override
  Stream<Status> watchStatus() async* {
    yield _status;
    yield* _changes.stream;
  }

  @override
  int nowUs() => time;

  @override
  Future<void> close() async => commands.add('close');
}

Beat beatAt(int heardAtUs, {required int note}) => Beat(
  heardAtUs: heardAtUs,
  isCountIn: false,
  bar: 0,
  note: note,
  stroke: note == 0 ? Stroke.accent : Stroke.normal,
  bpm: 120,
);
