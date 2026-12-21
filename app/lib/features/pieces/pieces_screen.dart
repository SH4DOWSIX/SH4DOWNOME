import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library_editor.dart';
import '../../data/piece_editor.dart';
import '../../data/settings_editor.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/controls/text_entry.dart';
import '../../shared/name_dialog.dart';
import '../../shared/reveal.dart';
import '../../shared/theme.dart';
import 'delete_piece.dart';
import 'new_piece.dart';
import 'piece_row.dart';

/// All pieces, to open, make, rename and delete them.
class PiecesScreen extends ConsumerStatefulWidget {
  const PiecesScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<PiecesScreen> createState() => _PiecesScreenState();
}

class _PiecesScreenState extends ConsumerState<PiecesScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  /// The piece that shows Rename and Delete, by its place in the library.
  int? _withActions;

  LibraryEditor get _editor => ref.read(libraryProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final library = ref.read(libraryProvider);
      final row = library.search('').indexOf(library.openIndex);
      revealRow(_scroll, row, PieceRow.height);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _switchActions(int index) =>
      setState(() => _withActions = index == _withActions ? null : index);

  void _hideActions() => setState(() => _withActions = null);

  void _open(int index) {
    _editor.openPiece(index);
    widget.onClose();
  }

  Future<void> _make() async {
    final isMade = await makeNewPiece(context, ref);
    if (isMade && mounted) widget.onClose();
  }

  Future<void> _rename(int index) async {
    final library = ref.read(libraryProvider);
    final oldName = library.pieces[index].name;
    final wording = ref.read(wordingProvider);
    final name = await askForName(
      context,
      title: 'Rename ${wording.oneInText}',
      action: 'Rename',
      thing: wording.oneInText,
      name: oldName,
      taken: library.names.difference({oldName}),
    );
    if (name == null || !mounted) return;
    _editor.renamePiece(index, name);
    _hideActions();
  }

  Future<void> _delete(int index) async {
    final piece = ref.read(libraryProvider).pieces[index];
    final isSure = await askToDeletePiece(context, piece);
    if (!isSure || !mounted) return;
    _editor.deletePiece(index);
    _hideActions();
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = ref.watch(isSpeedTrainerRunningProvider);
    final wording = ref.watch(wordingProvider);
    return Sheet(
      title: wording.many,
      onClose: widget.onClose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SearchLine(
            controller: _search,
            label: 'Search ${wording.manyInText}',
            onChanged: _hideActions,
          ),
          Expanded(child: _list(isLocked: isLocked)),
          SizedBox(
            height: 60,
            child: TextButton(
              label: 'New ${wording.oneInText}',
              fontSize: 20,
              color: Accent.startOf(context),
              textColor: AppColors.white,
              onPressed: isLocked ? null : () => unawaited(_make()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list({required bool isLocked}) {
    final library = ref.watch(libraryProvider);
    final found = library.search(_search.text);
    if (found.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'No ${ref.watch(wordingProvider).manyInText} found',
          style: AppText.quiet,
        ),
      );
    }
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: ListView.builder(
        controller: _scroll,
        itemCount: found.length,
        itemBuilder: (_, row) {
          final index = found[row];
          final isOpen = index == library.openIndex;
          return PieceRow(
            name: library.pieces[index].name,
            isOpen: isOpen,
            hasActions: index == _withActions,
            onPressed: isLocked ? null : () => _open(index),
            onDotsPressed: () => _switchActions(index),
            onRename: () => unawaited(_rename(index)),
            // Another piece would take its place.
            onDelete: isLocked && isOpen
                ? null
                : () => unawaited(_delete(index)),
          );
        },
      ),
    );
  }
}

class _SearchLine extends StatelessWidget {
  const _SearchLine({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;

  /// For a screen reader.
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 53,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        spacing: 12,
        children: [
          const AppIcon(AppIcons.search, size: 20, color: AppColors.quietText),
          Expanded(
            child: TextEntry(
              controller: controller,
              label: label,
              hint: 'Search',
              onChanged: (_) => onChanged(),
            ),
          ),
        ],
      ),
    );
  }
}
