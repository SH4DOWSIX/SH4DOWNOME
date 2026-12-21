import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'library_editor.dart';
import 'piece.dart';

/// The open piece. Every edit is heard straight away.
final pieceProvider = NotifierProvider<PieceEditor, Piece>(PieceEditor.new);

/// While it runs, the tempo is its own, and the sections cannot be changed.
final isSpeedTrainerRunningProvider = Provider<bool>((ref) {
  final status = ref.watch(statusProvider).value;
  return status != null &&
      status.isPlaying &&
      status.practice.speedTrainer != null;
});

class PieceEditor extends Notifier<Piece> {
  /// What a polyrhythm starts with.
  static const _firstPolyrhythm = Polyrhythm(
    main: 3,
    secondary: 2,
    isPerBeat: true,
  );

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

  void removeSection() => _play(_piece.removeSection());

  /// The same section goes on, so there is nothing new to hear.
  void moveSection(int places) => _keep(_piece.moveSection(places));

  void switchPolyrhythm() {
    final section = _piece.section;
    final next = section.polyrhythm == null ? _firstPolyrhythm : null;
    changeRhythm(section.withPolyrhythm(next));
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
