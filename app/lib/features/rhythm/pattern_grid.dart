import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library_editor.dart';
import '../../data/piece_editor.dart';
import '../../data/rhythm_editor.dart';
import '../../engine/engine.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/choice_grid.dart';
import '../../shared/delete_dialog.dart';
import 'pattern_cell.dart';

/// The built-in subdivisions that fit the time signature in three groups, and the custom patterns.
class PatternGrid extends ConsumerStatefulWidget {
  const PatternGrid({required this.onOpenPatternEditor, super.key});

  /// With the place of the saved pattern to change, or null for a new one.
  final ValueChanged<int?> onOpenPatternEditor;

  @override
  ConsumerState<PatternGrid> createState() => _PatternGridState();
}

class _PatternGridState extends ConsumerState<PatternGrid> {
  /// The last one is for custom patterns.
  static const _groups = {
    SubdivisionGroup.standard: 'Standard',
    SubdivisionGroup.composite: 'Composite',
    SubdivisionGroup.tuplet: 'Tuplets',
    null: 'Custom',
  };

  late SubdivisionGroup? _group = _groupInUse();

  List<Subdivision> _builtIn(Section section) => ref
      .read(engineProvider)
      .subdivisionsIn(section.timeTop, section.timeBottom);

  SubdivisionGroup? _groupInUse() {
    final section = ref.read(pieceProvider).section;
    if (section.isCustom) return null;
    for (final subdivision in _builtIn(section)) {
      if (_isWrittenLike(subdivision.notes, section.notes)) {
        return subdivision.group;
      }
    }
    return SubdivisionGroup.standard;
  }

  /// Silencing notes does not make it another subdivision.
  static bool _isWrittenLike(List<Note> a, List<Note> b) {
    (NoteValue, bool, int?) written(Note note) =>
        (note.value, note.isDotted, note.tuplet);
    return listEquals(a.map(written).toList(), b.map(written).toList());
  }

  Future<void> _delete(int index) async {
    final isSure = await askToDelete(
      context,
      name: ref.read(libraryProvider).patterns[index].name,
      consequence: 'Sections that use it keep their notes.',
    );
    if (!isSure || !mounted) return;
    ref.read(libraryProvider.notifier).deletePattern(index);
  }

  @override
  Widget build(BuildContext context) {
    final section = ref.watch(pieceProvider.select((piece) => piece.section));
    // A pattern that was just saved is in the Custom group.
    ref.listen(libraryProvider.select((library) => library.patterns.length), (
      before,
      after,
    ) {
      if (after > (before ?? after)) setState(() => _group = null);
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceGrid(
          columns: _groups.length,
          rowHeight: 44,
          children: [
            for (final MapEntry(key: group, value: label) in _groups.entries)
              TextButton(
                label: label,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                isOn: group == _group,
                onPressed: () => setState(() => _group = group),
              ),
          ],
        ),
        ..._group == null ? _custom(section) : [_subdivisions(section)],
      ],
    );
  }

  Widget _subdivisions(Section section) {
    final editor = ref.read(rhythmEditorProvider);
    bool isInUse(List<Note> notes) =>
        !section.isCustom &&
        section.polyrhythm == null &&
        _isWrittenLike(notes, section.notes);
    return _cells([
      for (final Subdivision(:group, :name, :notes) in _builtIn(section))
        if (group == _group)
          PatternCell(
            name: name,
            notes: notes,
            isInUse: isInUse(notes),
            // Pressing it again leaves silenced notes silent.
            onPressed: () =>
                isInUse(notes) ? null : editor.useSubdivision(notes),
          ),
    ]);
  }

  List<Widget> _custom(Section section) {
    final editor = ref.read(rhythmEditorProvider);
    final patterns = ref.watch(
      libraryProvider.select((library) => library.patterns),
    );
    final inUse = section.isCustom && section.polyrhythm == null
        ? patterns.indexWhere(
            (pattern) => listEquals(pattern.notes, section.notes),
          )
        : -1;
    return [
      _cells([
        for (final (index, pattern) in patterns.indexed)
          PatternCell(
            name: pattern.name,
            notes: pattern.notes,
            isInUse: index == inUse,
            // Not written for this beat, such as eighth duplets in 4/4
            onPressed: editor.canUse(pattern)
                ? () => editor.usePattern(pattern)
                : null,
          ),
      ]),
      if (inUse >= 0)
        ChoiceGrid(
          columns: 2,
          rowHeight: 44,
          children: [
            TextButton(
              label: 'Edit',
              onPressed: () => widget.onOpenPatternEditor(inUse),
            ),
            TextButton(
              label: 'Delete',
              onPressed: () => unawaited(_delete(inUse)),
            ),
          ],
        ),
    ];
  }

  /// Shares a line with the groups above it.
  Widget _cells(List<PatternCell> cells) => Transform.translate(
    offset: const Offset(0, -1),
    child: ChoiceGrid(
      columns: 3,
      rowHeight: PatternCell.height,
      children: [
        ...cells,
        NewPatternCell(onPressed: () => widget.onOpenPatternEditor(null)),
      ],
    ),
  );
}
