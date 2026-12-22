import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/name_dialog.dart';
import '../../shared/reveal.dart';
import '../../shared/theme.dart';
import 'section_row.dart';

/// The sections of the piece, and the buttons to move, add and remove them.
class SectionList extends ConsumerStatefulWidget {
  const SectionList({required this.onAddRangePressed, super.key});

  final VoidCallback onAddRangePressed;

  /// Enough for the buttons and one section.
  static const smallestHeight = _Header.height + SectionRow.height;

  @override
  ConsumerState<SectionList> createState() => _SectionListState();
}

class _SectionListState extends ConsumerState<SectionList> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      pieceProvider.select((piece) => (piece.name, piece.selected)),
      // A new section only has its place after the next frame.
      (_, chosen) => WidgetsBinding.instance.addPostFrameCallback(
        (_) => revealRow(_scroll, chosen.$2, SectionRow.height),
      ),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _rename() async {
    final label = await askForName(
      context,
      title: 'Rename section',
      action: 'Rename',
      thing: 'section',
      name: ref.read(pieceProvider).section.label,
    );
    if (label == null || !mounted) return;
    ref.read(pieceProvider.notifier).renameSection(label);
  }

  @override
  Widget build(BuildContext context) {
    final piece = ref.watch(pieceProvider);
    final isLocked = ref.watch(isSpeedTrainerRunningProvider);
    final editor = ref.read(pieceProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(onAddRangePressed: widget.onAddRangePressed),
        Expanded(
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context)
                .copyWith(scrollbars: false),
            child: ListView.builder(
              controller: _scroll,
              itemExtent: SectionRow.height,
              itemCount: piece.sections.length,
              itemBuilder: (_, index) {
                final isSelected = index == piece.selected;
                return SectionRow(
                  number: index + 1,
                  section: piece.sections[index],
                  isSelected: isSelected,
                  // Renaming takes a hold, so that a second tap does not do it by mistake.
                  onPressed: isLocked
                      ? null
                      : () {
                          if (!isSelected) editor.select(index);
                        },
                  onLongPressed: () {
                    if (!isSelected) editor.select(index);
                    unawaited(_rename());
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.onAddRangePressed});

  static const height = 44.0;

  final VoidCallback onAddRangePressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final piece = ref.watch(pieceProvider);
    final editor = ref.read(pieceProvider.notifier);
    final isLocked = ref.watch(isSpeedTrainerRunningProvider);
    Widget button(AppIcons icon, String label, VoidCallback? onPressed) =>
        IconButton(
          icon: icon,
          label: label,
          size: const Size(36, height),
          iconSize: 20,
          onPressed: isLocked ? null : onPressed,
        );
    return Container(
      height: height,
      padding: const EdgeInsets.only(left: 16, right: 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: const Text(
                'Sections',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.strong,
              ),
            ),
          ),
          button(
            AppIcons.up,
            'Move section up',
            piece.isFirstSelected ? null : () => editor.moveSection(-1),
          ),
          button(
            AppIcons.down,
            'Move section down',
            piece.isLastSelected ? null : () => editor.moveSection(1),
          ),
          button(AppIcons.addSection, 'Add section', editor.addSection),
          button(
            AppIcons.addSectionRange,
            'Add section range',
            onAddRangePressed,
          ),
          button(
            AppIcons.removeSection,
            'Remove section',
            piece.sections.length == 1 ? null : editor.removeSection,
          ),
        ],
      ),
    );
  }
}
