import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'generated/api.dart';
import 'generated/section.dart';

export 'generated/api.dart' show Beat, BeatStyle, SoundSet, Status;
export 'generated/section.dart'
    hide
        barOf,
        beatsInBar,
        canBeWritten,
        isCompound,
        readOldSection,
        subdivisionsIn;

/// The playback engine, as the rest of the app sees it.
///
/// It does all the timing. Dart sends commands, and draws the beats it reports.
abstract interface class Engine {
  static const slowestTempo = 1;
  static const fastestTempo = 300;

  static const mostBeats = 32;

  /// On each side of a polyrhythm's ratio. The engine can play 1, but that is no polyrhythm.
  static const fewestPulses = 2;
  static const mostPulses = 16;

  /// The bottom numbers that a time signature can have.
  static const noteValues = [2, 4, 8, 16];

  /// Starts from the first beat.
  void start(Practice practice);

  /// Applies while playing: a new timer value counts from now, and the speed trainer starts or
  /// stops at the next bar. While stopped, the next start brings them.
  void changePractice(Practice practice);

  void stop();

  /// Applies from the next note.
  void changeTempo(int bpm);

  /// Applies from the next bar.
  void changeSection(Section section);

  /// Changes how this section plays from the next bar. The tempo goes on as it is heard.
  void changeRhythm(Section section);

  /// Applies from the next note. Beats without a setting are not accented.
  void changeAccents(List<bool> accents);

  /// From 0, which is silent, to 100.
  void changeVolume(int percent);

  /// Applies from the next click.
  void changeSound(SoundSet sound);

  /// Like [changeSound], and while stopped, one accented click plays at once.
  void trySound(SoundSet sound);

  /// Whether this can be given to [changeSection] and [barOf].
  bool canPlay(Section section);

  /// Whether this time signature is compound, with beats of a dotted note: a top number of 6, 9,
  /// 12 or a larger multiple of three, over any bottom number. 6/8 has dotted-quarter beats, 6/4 dotted halves.
  bool isCompound(int timeTop, int timeBottom);

  /// How many beats a bar of this time signature has: 6/8 and 6/4 have two.
  int beatsInBar(int timeTop, int timeBottom);

  /// Whether this note is written this way in this time signature. Any note can be plain, any
  /// but a 64th dotted, any but a whole note a triplet. Other tuplets fill one beat, so they are
  /// written in the one note that does so: five 16ths with a quarter-note beat, five eighths with
  /// a half-note beat.
  bool canWrite(Note note, int timeTop, int timeBottom);

  /// A section saved before 5.0.1 or by the Qt app, which counted a quarter-note beat in every
  /// simple time signature, written for the beat its time signature has now. It sounds the same,
  /// unless the time signature has become compound, as 6/4 has: then its tempo is a third,
  /// rounded to whole BPM.
  OldSection readOldSection(Section section);

  /// The built-in subdivisions that fit this time signature, written in its beat's notes. The
  /// first is the beat note itself.
  List<Subdivision> subdivisionsIn(int timeTop, int timeBottom);

  /// Where every note of this section is in the bar.
  Bar barOf(Section section);

  void openBeatWindow();

  /// The status tells when it is gone.
  void closeBeatWindow();

  /// Whether it stays above all other windows, now or once it is opened.
  void keepBeatWindowOnTop(bool isOnTop);

  /// How every window draws the beat: the accent colour as `0xRRGGBB`, how much later than the
  /// sound leaves the computer, and the Beat Window's styles without and with a polyrhythm.
  void changeLook({
    required int accentRgb,
    required int visualSyncMs,
    required BeatStyle style,
    required BeatStyle polyrhythmStyle,
  });

  /// Every note from now on, each reported shortly before it is heard.
  Stream<Beat> watchBeats();

  /// The status now, and again each time it changes. In the Beat Window, it ends when the window
  /// should close.
  Stream<Status> watchStatus();

  /// The time now in microseconds, on the clock that beats are reported with.
  int nowUs();

  /// Fades out and lets go of the sound card. Ends [watchBeats] and [watchStatus].
  Future<void> close();
}

/// Set where the app starts.
final engineProvider = Provider<Engine>(
  (ref) => throw StateError('The engine has not been loaded'),
);

final statusProvider = StreamProvider<Status>(
  (ref) => ref.watch(engineProvider).watchStatus(),
);
