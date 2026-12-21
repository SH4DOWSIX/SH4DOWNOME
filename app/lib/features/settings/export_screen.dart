import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library_editor.dart';
import '../../data/piece_file.dart';
import '../../data/piece_files.dart';
import '../../data/settings_editor.dart';
import 'choose_pieces.dart';

/// Saves the chosen pieces, and all custom patterns as the Qt app does, to a file the user chooses.
/// Once it is saved, it goes back to Settings.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  late var _chosen = ref.read(libraryProvider).names;
  String? _problem;

  Future<void> _export() async {
    final library = ref.read(libraryProvider);
    final wording = ref.read(wordingProvider);
    final text = writeExportFile([
      for (final piece in library.pieces)
        if (_chosen.contains(piece.name)) piece,
    ], library.patterns);
    final day = DateTime.now().toIso8601String().substring(0, 10);
    try {
      final isSaved = await ref
          .read(pieceFilesProvider)
          .save(text, suggestedName: 'SH4DOWNOME ${wording.manyInText} $day');
      if (isSaved && mounted) widget.onClose();
    } on Exception {
      if (mounted) {
        setState(
          () => _problem = 'The ${wording.manyInText} could not be saved',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final wording = ref.watch(wordingProvider);
    return ChoosePieces(
      title: 'Export ${wording.manyInText}',
      wording: wording,
      verb: 'Export',
      names: [
        for (final index in library.search('')) library.pieces[index].name,
      ],
      chosen: _chosen,
      onChanged: (chosen) => setState(() => _chosen = chosen),
      onClose: widget.onClose,
      onAction: () => unawaited(_export()),
      message: _problem,
    );
  }
}
