import 'dart:async';

import 'package:sh4downome/engine/engine.dart';

/// Follows commands at once, and reports only the beats a test gives it.
class FakeEngine implements Engine {
  FakeEngine({bool isPlaying = false, int bpm = 120})
    : _status = statusWith(isPlaying: isPlaying, bpm: bpm);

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

  void _change({
    bool? isPlaying,
    int? bpm,
    bool? isBeatWindowOpen,
    bool? isBeatWindowOnTop,
  }) => show(
    statusWith(
      isPlaying: isPlaying ?? _status.isPlaying,
      bpm: bpm ?? _status.bpm,
      isBeatWindowOpen: isBeatWindowOpen ?? _status.isBeatWindowOpen,
      isBeatWindowOnTop: isBeatWindowOnTop ?? _status.isBeatWindowOnTop,
    ),
  );

  /// As when the main window is closed.
  Future<void> endStatus() => _changes.close();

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
  void openBeatWindow() {
    commands.add('open beat window');
    _change(isBeatWindowOpen: true);
  }

  @override
  void closeBeatWindow() {
    commands.add('close beat window');
    _change(isBeatWindowOpen: false);
  }

  @override
  void keepBeatWindowOnTop(bool isOnTop) {
    commands.add('on top $isOnTop');
    _change(isBeatWindowOnTop: isOnTop);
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

Status statusWith({
  bool isPlaying = false,
  int bpm = 120,
  String? message,
  bool isBeatWindowOpen = false,
  bool isBeatWindowOnTop = false,
}) => Status(
  isPlaying: isPlaying,
  bpm: bpm,
  beatsPerBar: 4,
  message: message,
  isBeatWindowOpen: isBeatWindowOpen,
  isBeatWindowOnTop: isBeatWindowOnTop,
);

Beat beatAt(int heardAtUs, {required int note}) => Beat(
  heardAtUs: heardAtUs,
  isCountIn: false,
  bar: 0,
  note: note,
  stroke: note == 0 ? Stroke.accent : Stroke.normal,
  bpm: 120,
);
