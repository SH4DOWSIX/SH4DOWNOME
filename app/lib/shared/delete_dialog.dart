import 'package:flutter/widgets.dart';

import 'controls/dialog.dart';
import 'theme.dart';

/// Asks whether to delete something, and says what else that does.
Future<bool> askToDelete(
  BuildContext context, {
  required String name,
  required String consequence,
}) async {
  final isSure = await openDialog<bool>(
    context,
    (context) => Dialog(
      title: 'Delete “$name”?',
      action: 'Delete',
      isDangerous: true,
      onAction: () => Navigator.of(context).pop(true),
      child: Text(
        '$consequence This cannot be undone.',
        style: const TextStyle(color: AppColors.quietText),
      ),
    ),
  );
  return isSure ?? false;
}
