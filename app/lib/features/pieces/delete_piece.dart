import 'package:flutter/widgets.dart';

import '../../data/piece.dart';
import '../../shared/controls/dialog.dart';
import '../../shared/theme.dart';

/// Asks whether to delete this piece.
Future<bool> askToDelete(BuildContext context, Piece piece) async {
  final sections = piece.sections.length;
  final whatElse = sections == 1
      ? 'Its section is deleted too.'
      : 'Its $sections sections are deleted too.';
  final isSure = await openDialog<bool>(
    context,
    (context) => Dialog(
      title: 'Delete “${piece.name}”?',
      action: 'Delete',
      isDangerous: true,
      onAction: () => Navigator.of(context).pop(true),
      child: Text(
        '$whatElse This cannot be undone.',
        style: const TextStyle(color: AppColors.quietText),
      ),
    ),
  );
  return isSure ?? false;
}
