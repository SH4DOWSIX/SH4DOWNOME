import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/data/library.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/engine/engine.dart';
import 'package:sh4downome/features/gallery/dial_samples.dart';

import '../../support/fake_engine.dart';
import '../../support/open_app.dart';
import '../../support/real_engine.dart';

/// A phone on its side is low, so every screen has to fit there. Anything that does not fit fails
/// the test.
void main() {
  late Engine music;
  setUpAll(() async => music = await loadRealEngine());

  Future<void> press(WidgetTester tester, Pattern label) async {
    await tester.ensureVisible(find.bySemanticsLabel(label).last);
    await tester.tap(find.bySemanticsLabel(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    final notes = equalNotes(4, NoteValue.sixteenth);
    final section = designPiece.section.copyWith(notes: notes, isCustom: true);
    await openApp(
      tester,
      FakeEngine(
        status: statusWith(section: section),
        music: music,
      ),
      size: phoneOnItsSide,
      library: Library(
        pieces: [
          Piece(name: 'Piece', sections: [section]),
        ],
        patterns: [SavedPattern(name: 'Custom Pattern', notes: notes)],
      ),
      hasOwnWindows: false,
    );
  }

  final screens = <String, List<Pattern>>{
    'Pieces': [RegExp('^Piece: ')],
    'Settings': ['Settings'],
    'Click sound': ['Settings', RegExp('^Click sound: ')],
    'Accent colour': ['Settings', 'Accent: custom colour'],
    'Call them': ['Settings', RegExp('^Call them: ')],
    'Style': ['Settings', RegExp('^Style: ')],
    'Style with a polyrhythm': ['Settings', RegExp('^With a polyrhythm: ')],
    'Export': ['Settings', RegExp('^Export ')],
    'a new piece': ['New piece'],
    'Time': [RegExp('^Time: ')],
    'Subdivision': [RegExp('^Time: '), 'Subdivision'],
    'Polyrhythm': [RegExp('^Time: '), 'Polyrhythm'],
    'the pattern editor': [RegExp('^Time: '), 'Subdivision', 'Edit'],
    'Timer and speed': [RegExp('^Timer: ')],
    'Add section range': ['Add section range'],
    'the Beat Window': ['Beat Window'],
  };
  for (final MapEntry(key: name, value: presses) in screens.entries) {
    testWidgets('$name fits', (tester) async {
      await open(tester);
      for (final label in presses) {
        await press(tester, label);
      }
    });
  }
}
