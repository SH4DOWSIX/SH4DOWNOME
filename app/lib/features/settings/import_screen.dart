import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library.dart';
import '../../data/library_editor.dart';
import '../../data/piece_editor.dart';
import '../../data/settings_editor.dart';
import 'choose_pieces.dart';

/// The pieces found in a file, to choose which to add. Each takes the place of the one with its
/// name. Once they are added, it goes back to Settings.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({
    required this.found,
    required this.onClose,
    this.problem,
    super.key,
  });

  final ReadPieces found;

  /// Why nothing was found, if the file could not be read.
  final String? problem;
  final VoidCallback onClose;

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  /// In the order of the alphabet.
  late final _names = [for (final piece in widget.found.pieces) piece.name]
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  /// Those that cannot be chosen are left out when they are added.
  late var _chosen = _names.toSet();

  /// While the speed trainer runs, the open piece stays as it is, as no other can be opened.
  static Set<String> _locked({
    required bool isTrainerRunning,
    required String openName,
  }) => isTrainerRunning ? {openName} : const {};

  void _import(Set<String> chosen) {
    ref.read(libraryProvider.notifier).importPieces([
      for (final piece in widget.found.pieces)
        if (chosen.contains(piece.name)) piece,
    ], widget.found.patterns);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final wording = ref.watch(wordingProvider);
    final yours = ref.watch(libraryProvider.select((library) => library.names));
    final names = _names;
    final locked = _locked(
      isTrainerRunning: ref.watch(isSpeedTrainerRunningProvider),
      openName: ref.watch(
        libraryProvider.select((library) => library.piece.name),
      ),
    );
    final chosen = _chosen.difference(locked);
    return ChoosePieces(
      title: 'Import ${wording.manyInText}',
      wording: wording,
      verb: 'Import',
      names: names,
      chosen: chosen,
      locked: locked,
      notes: {
        for (final name in names)
          if (yours.contains(name)) name: 'Replaces yours',
      },
      onChanged: (chosen) => setState(() => _chosen = chosen),
      onClose: widget.onClose,
      onAction: () => _import(chosen),
      emptyText: 'No ${wording.manyInText} in this file',
      message: widget.problem ?? widget.found.whatIsMissing,
    );
  }
}
