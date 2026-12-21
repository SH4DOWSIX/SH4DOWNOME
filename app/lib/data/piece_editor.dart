import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'library_editor.dart';
import 'piece.dart';
import 'section_range.dart';

/// The open piece. Every edit is heard straight away.
final pieceProvider = NotifierProvider<PieceEditor, Piece>(PieceEditor.new);

/// While it runs, the tempo is its own, and the sections cannot be changed.
final isSpeedTrainerRunningProvider = Provider<bool>((ref) {
  final status = ref.watch(statusProvider).value;
  return status != null &&
      status.isPlaying &&
      status.practice.speedTrainer != null;
});

/// The ratio that a polyrhythm has when it is switched on: the one it had last.
final lastPolyrhythmProvider = NotifierProvider<LastPolyrhythm, Polyrhythm>(
  LastPolyrhythm.new,
);

class LastPolyrhythm extends Notifier<Polyrhythm> {
  @override
  Polyrhythm build() =>
      const Polyrhythm(main: 3, secondary: 2, isPerBeat: true);

  void remember(Polyrhythm ratio) => state = ratio;
}

class PieceEditor extends Notifier<Piece> {
  Engine get _engine => ref.read(engineProvider);

  @override
  Piece build() =>
      ref.watch(libraryProvider.select((library) => library.piece));

  Piece get _piece => ref.read(libraryProvider).piece;

  void _keep(Piece piece) =>
      ref.read(libraryProvider.notifier).replacePiece(piece);

  /// The nearest possible tempo, from the next note.
  void changeTempo(int bpm) {
    final possible = bpm.clamp(Engine.slowestTempo, Engine.fastestTempo);
    if (!ref.read(isSpeedTrainerRunningProvider)) {
      _keep(_piece.replaceSection(_piece.section.copyWith(bpm: possible)));
    }
    _engine.changeTempo(possible);
  }

  void select(int index) {
    if (index != _piece.selected) _play(_piece.select(index));
  }

  /// The engine hears of it too, because the Beat Window shows the name.
  void renameSection(String label) {
    final section = _piece.section;
    if (label == section.label) return;
    _play(_piece.replaceSection(section.copyWith(label: label)));
  }

  void addSection() => _play(_piece.addSection());

  /// The chosen section goes on, at the tempo the range starts from.
  void addRange(SectionRange range) {
    if (ref.read(isSpeedTrainerRunningProvider)) return;
    final tempo = _piece.section.bpm;
    _keep(_piece.addRange(range));
    if (range.from != tempo) _engine.changeTempo(range.from);
  }

  void removeSection() => _play(_piece.removeSection());

  /// The same section goes on, so there is nothing new to hear.
  void moveSection(int places) => _keep(_piece.moveSection(places));

  void switchPolyrhythm() {
    final section = _piece.section;
    final last = ref.read(lastPolyrhythmProvider.notifier);
    if (section.polyrhythm case final ratio?) last.remember(ratio);
    changeRhythm(
      section.withPolyrhythm(section.polyrhythm == null ? last.state : null),
    );
  }

  /// Puts this in place of the chosen section. Only its rhythm may be different.
  void changeRhythm(Section section) {
    _keep(_piece.replaceSection(section));
    _engine.changeRhythm(section);
  }

  void changeAccents(List<bool> accents) {
    _keep(_piece.replaceSection(_piece.section.copyWith(accents: accents)));
    _engine.changeAccents(accents);
  }

  void _play(Piece piece) {
    if (identical(piece, _piece)) return;
    _keep(piece);
    _engine.changeSection(piece.section);
  }
}
