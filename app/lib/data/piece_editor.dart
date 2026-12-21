import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'first_section.dart';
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
  Piece build() => const Piece(name: 'New piece', sections: [firstSection]);

  /// The nearest possible tempo, from the next note.
  void changeTempo(int bpm) {
    final possible = bpm.clamp(Engine.slowestTempo, Engine.fastestTempo);
    if (!ref.read(isSpeedTrainerRunningProvider)) {
      state = state.replaceSection(state.section.copyWith(bpm: possible));
    }
    _engine.changeTempo(possible);
  }

  void select(int index) {
    if (index != state.selected) _play(state.select(index));
  }

  void addSection() => _play(state.addSection());

  void removeSection() => _play(state.removeSection());

  /// The same section goes on, so there is nothing new to hear.
  void moveSection(int places) => state = state.moveSection(places);

  void switchPolyrhythm() {
    final section = state.section;
    final next = section.polyrhythm == null ? _firstPolyrhythm : null;
    _play(state.replaceSection(section.withPolyrhythm(next)));
  }

  void _play(Piece piece) {
    if (identical(piece, state)) return;
    state = piece;
    _engine.changeSection(piece.section);
  }
}
