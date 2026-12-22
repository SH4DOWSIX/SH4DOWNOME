import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/shared/notation/notation.dart';
import 'package:sh4downome/shared/tempo_dial.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';
import '../../support/real_engine.dart';

/// The tempo says which note it counts, as a score does: ♩. = 120 in 6/8.
void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  for (final (top, bottom, name, beats) in [
    (4, 4, 'quarter notes', 4),
    (6, 8, 'dotted quarter notes', 2),
    (2, 2, 'half notes', 2),
    (3, 8, 'eighth notes', 3),
  ]) {
    testWidgets('in $top/$bottom the tempo counts $name', (tester) async {
      final section = designPiece.section.copyWith(
        timeTop: top,
        timeBottom: bottom,
        accents: [true, for (var beat = 1; beat < beats; beat++) false],
        notes: [music.subdivisionsIn(top, bottom).first.notes.single],
      );
      final engine = FakeEngine(
        status: statusWith(section: section),
        music: music,
      );
      await openApp(
        tester,
        engine,
        piece: Piece(name: 'Piece', sections: [section]),
      );
      expect(find.bySemanticsLabel('Counting $name'), findsOneWidget);
      final drawn = tester.widget<Notation>(
        find.descendant(
          of: find.byType(TempoDial),
          matching: find.byType(Notation),
        ),
      );
      expect(drawn.notes, section.notes);
    });
  }
}
