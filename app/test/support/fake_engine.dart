import 'dart:async';
import 'dart:typed_data';

import 'package:sh4downome/data/first_section.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';

/// Follows commands at once, and reports only the beats a test gives it.
class FakeEngine implements Engine {
  FakeEngine({Status? status, this.music}) : _status = status ?? statusWith();

  /// The real engine, if a test needs its knowledge of music. It plays nothing.
  final Engine? music;

  final commands = <String>[];

  /// What [nowUs] gives.
  var time = 0;

  final _beats = StreamController<Beat>.broadcast();
  final _changes = StreamController<Status>.broadcast();
  Status _status;

  Status get status => _status;

  void report(Beat beat) => _beats.add(beat);

  void show(Status status) {
    _status = status;
    _changes.add(status);
  }

  /// As when the main window is closed.
  Future<void> endStatus() => _changes.close();

  @override
  void start(Practice practice) {
    commands.add('start');
    show(
      _status.copyWith(
        isPlaying: true,
        practice: practice,
        hasTrainerTempo: practice.speedTrainer != null,
      ),
    );
  }

  @override
  void changePractice(Practice practice) {
    commands.add('practice ${describe(practice)}');
    if (!_status.isPlaying) return;
    show(
      _status.copyWith(
        practice: practice,
        hasTrainerTempo:
            _status.hasTrainerTempo || practice.speedTrainer != null,
      ),
    );
  }

  @override
  void stop() {
    commands.add('stop');
    show(_status.copyWith(isPlaying: false, hasTrainerTempo: false));
  }

  @override
  void changeTempo(int bpm) {
    commands.add('tempo $bpm');
    if (_status.isPlaying && _status.practice.speedTrainer != null) return;
    show(
      _status.copyWith(
        section: _status.section?.copyWith(bpm: bpm),
        hasTrainerTempo: false,
      ),
    );
  }

  @override
  void changeSection(Section section) {
    commands.add('section ${section.label}');
    show(_status.copyWith(section: section, barId: _status.barId + 1));
  }

  @override
  void changeRhythm(Section section) {
    commands.add('rhythm ${section.timeTop}/${section.timeBottom}');
    show(_status.copyWith(section: section, barId: _status.barId + 1));
  }

  @override
  void changeAccents(List<bool> accents) {
    commands.add('accents ${accents.map((on) => on ? 1 : 0).join()}');
    show(
      _status.copyWith(section: _status.section?.copyWith(accents: accents)),
    );
  }

  @override
  void changeVolume(int percent) => commands.add('volume $percent');

  @override
  void changeSound(SoundSet sound) => commands.add('sound ${sound.name}');

  @override
  void trySound(SoundSet sound) => commands.add('try sound ${sound.name}');

  @override
  bool canPlay(Section section) =>
      music?.canPlay(section) ?? section.notes.isNotEmpty;

  @override
  bool isCompound(int timeTop, int timeBottom) =>
      music?.isCompound(timeTop, timeBottom) ??
      (timeTop > 3 && timeTop % 3 == 0);

  @override
  int beatsInBar(int timeTop, int timeBottom) =>
      music?.beatsInBar(timeTop, timeBottom) ?? timeTop;

  @override
  bool canWrite(Note note, int timeTop, int timeBottom) =>
      music?.canWrite(note, timeTop, timeBottom) ?? true;

  /// Without [music], as it was.
  @override
  OldSection readOldSection(Section section) =>
      music?.readOldSection(section) ??
      OldSection(section: section, isExact: true);

  @override
  List<Subdivision> subdivisionsIn(int timeTop, int timeBottom) =>
      music?.subdivisionsIn(timeTop, timeBottom) ?? const [];

  /// Without [music], good enough for equal notes in simple time.
  @override
  Bar barOf(Section section) {
    if (music case final music?) return music.barOf(section);
    final perBeat = section.notes.length;
    return Bar(
      length: section.timeTop.toDouble(),
      beatsPerBar: section.timeTop,
      notes: [
        for (var beat = 0; beat < section.timeTop; beat++)
          for (final (index, note) in section.notes.indexed)
            BarNote(
              position: beat + index / perBeat,
              stroke: index == 0 && section.accents[beat]
                  ? Stroke.accent
                  : note.stroke,
            ),
      ],
      mainPulses: Float64List(0),
      secondaryPulses: Float64List(0),
    );
  }

  @override
  void openBeatWindow() {
    commands.add('open beat window');
    show(_status.copyWith(isBeatWindowOpen: true));
  }

  @override
  void closeBeatWindow() {
    commands.add('close beat window');
    show(_status.copyWith(isBeatWindowOpen: false));
  }

  @override
  void changeLook({
    required int accentRgb,
    required int visualSyncMs,
    BeatStyle style = BeatStyle.dial,
    BeatStyle polyrhythmStyle = BeatStyle.dial,
  }) =>
      // Only the status tells about it, so the commands stay as they were.
      show(
        _status.copyWith(
          accentRgb: accentRgb,
          visualSyncMs: visualSyncMs,
          style: style,
          polyrhythmStyle: polyrhythmStyle,
        ),
      );

  @override
  void keepBeatWindowOnTop(bool isOnTop) {
    commands.add('on top $isOnTop');
    show(_status.copyWith(isBeatWindowOnTop: isOnTop));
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

/// The first section of a new piece, with these changes.
Section sectionWith({
  String label = 'Section 1',
  int bpm = 120,
  int beats = 4,
  List<Note>? notes,
}) => Section(
  label: label,
  bpm: bpm,
  timeTop: beats,
  timeBottom: 4,
  accents: [for (var beat = 0; beat < beats; beat++) beat == 0],
  notes: notes ?? firstSection.notes,
  isCustom: false,
);

/// As short as the commands list can have it: `count-in, 5:00, +2/4 to 180`.
String describe(Practice practice) {
  final timer = practice.timerSeconds;
  final trainer = practice.speedTrainer;
  return [
    if (practice.hasCountIn) 'count-in',
    if (timer != null) '${timer ~/ 60}:${'${timer % 60}'.padLeft(2, '0')}',
    if (trainer != null)
      '+${trainer.stepBpm}/${trainer.barsPerStep} to ${trainer.highestBpm}',
  ].join(', ');
}

Status statusWith({
  bool isPlaying = false,
  Section? section = firstSection,
  Practice practice = const Practice(hasCountIn: false),
  int? timerFromUs,
  bool hasTrainerTempo = false,
  String? message,
  BeatStyle style = BeatStyle.dial,
  BeatStyle polyrhythmStyle = BeatStyle.dial,
}) => Status(
  isPlaying: isPlaying,
  timerFromUs: timerFromUs,
  hasTrainerTempo: hasTrainerTempo,
  section: section,
  barId: 1,
  practice: practice,
  message: message,
  isBeatWindowOpen: false,
  isBeatWindowOnTop: false,
  visualSyncMs: 0,
  style: style,
  polyrhythmStyle: polyrhythmStyle,
);

extension on Status {
  Status copyWith({
    bool? isPlaying,
    Section? section,
    int? barId,
    Practice? practice,
    bool? hasTrainerTempo,
    bool? isBeatWindowOpen,
    bool? isBeatWindowOnTop,
    int? accentRgb,
    int? visualSyncMs,
    BeatStyle? style,
    BeatStyle? polyrhythmStyle,
  }) => Status(
    isPlaying: isPlaying ?? this.isPlaying,
    timerFromUs: timerFromUs,
    hasTrainerTempo: hasTrainerTempo ?? this.hasTrainerTempo,
    section: section ?? this.section,
    barId: barId ?? this.barId,
    practice: practice ?? this.practice,
    message: message,
    isBeatWindowOpen: isBeatWindowOpen ?? this.isBeatWindowOpen,
    isBeatWindowOnTop: isBeatWindowOnTop ?? this.isBeatWindowOnTop,
    accentRgb: accentRgb ?? this.accentRgb,
    visualSyncMs: visualSyncMs ?? this.visualSyncMs,
    style: style ?? this.style,
    polyrhythmStyle: polyrhythmStyle ?? this.polyrhythmStyle,
  );
}

Beat beatAt(
  int heardAtUs, {
  required int note,
  int barId = 1,
  int bar = 0,
  int? rhythmBar,
  int bpm = 120,
  bool isCountIn = false,
}) => Beat(
  heardAtUs: heardAtUs,
  barId: barId,
  isCountIn: isCountIn,
  bar: bar,
  rhythmBar: rhythmBar ?? bar,
  note: note,
  stroke: note == 0 ? Stroke.accent : Stroke.normal,
  bpm: bpm,
);
