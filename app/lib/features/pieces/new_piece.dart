import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library_editor.dart';
import '../../data/settings_editor.dart';
import '../../shared/name_dialog.dart';

/// Asks for a name, and opens a new piece with it. Returns whether there is one.
Future<bool> makeNewPiece(BuildContext context, WidgetRef ref) async {
  final wording = ref.read(wordingProvider);
  final name = await askForName(
    context,
    title: 'New ${wording.oneInText}',
    action: 'Create',
    thing: wording.oneInText,
    taken: ref.read(libraryProvider).names,
  );
  if (name == null || !context.mounted) return false;
  ref.read(libraryProvider.notifier).addPiece(name);
  return true;
}
