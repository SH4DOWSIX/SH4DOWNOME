import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh4downome/app.dart';
import 'package:sh4downome/data/piece.dart';
import 'package:sh4downome/data/piece_editor.dart';
import 'package:sh4downome/engine/engine.dart';

import 'fake_engine.dart';

const narrowWindow = Size(390, 844);
const wideWindow = Size(1180, 800);

const _sixteenth = Note(
  value: NoteValue.sixteenth,
  isDotted: false,
  stroke: Stroke.normal,
);
const sixteenths = [_sixteenth, _sixteenth, _sixteenth, _sixteenth];

/// The piece in the approved designs.
final designPiece = Piece(
  name: '16th 4/4',
  sections: [
    for (final (label, bpm) in const [
      ('Section 1', 43),
      ('Section 2', 118),
      ('Section 3', 116),
      ('Section 4', 114),
      ('Section 5', 112),
      ('Kinda Okay', 110),
      ('Section 7', 108),
      ('Section 8', 106),
    ])
      sectionWith(label: label, bpm: bpm, notes: sixteenths),
  ],
);

class _OpenPiece extends PieceEditor {
  _OpenPiece(this._piece);

  final Piece _piece;

  @override
  Piece build() => _piece;
}

/// Opens a window of the app at this size, with this piece.
Future<void> openApp(
  WidgetTester tester,
  FakeEngine engine, {
  Widget app = const MainWindow(),
  Size size = narrowWindow,
  Piece? piece,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        engineProvider.overrideWithValue(engine),
        if (piece != null) pieceProvider.overrideWith(() => _OpenPiece(piece)),
      ],
      child: app,
    ),
  );
  await tester.pump();
  await tester.pump();
}
