import 'package:flutter/widgets.dart';

import '../../data/piece.dart';
import '../../shared/delete_dialog.dart';

/// Asks whether to delete this piece.
Future<bool> askToDeletePiece(BuildContext context, Piece piece) {
  final sections = piece.sections.length;
  final whatElse = sections == 1
      ? 'Its section is deleted too.'
      : 'Its $sections sections are deleted too.';
  return askToDelete(context, name: piece.name, consequence: whatElse);
}
