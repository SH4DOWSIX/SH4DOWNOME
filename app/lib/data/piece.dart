import 'package:flutter/foundation.dart';

import '../engine/engine.dart';
import 'section_range.dart';

/// A list of sections to practise, and the one that is chosen. It never changes: edits give a new
/// one.
class Piece {
  const Piece({required this.name, required this.sections, this.selected = 0});

  final String name;

  /// At least one.
  final List<Section> sections;

  /// The place of the chosen section in [sections].
  final int selected;

  Section get section => sections[selected];
  bool get isFirstSelected => selected == 0;
  bool get isLastSelected => selected == sections.length - 1;

  Piece rename(String name) =>
      Piece(name: name, sections: sections, selected: selected);

  Piece select(int index) => _with(sections, index);

  /// Puts this in place of the chosen section.
  Piece replaceSection(Section section) =>
      _with([...sections]..[selected] = section, selected);

  /// Gives the sections that play [old] as a custom pattern these notes instead.
  Piece changePattern(List<Note> old, List<Note> notes) => _with([
    for (final section in sections)
      section.isCustom && listEquals(section.notes, old)
          ? section.copyWith(notes: notes)
          : section,
  ], selected);

  /// Adds a copy of the chosen section below it, and chooses the copy.
  Piece addSection() => _with(
    [...sections]..insert(
      selected + 1,
      section.copyWith(label: 'Section ${sections.length + 1}'),
    ),
    selected + 1,
  );

  /// Gives the chosen section the tempo [range] starts from, and puts copies of it at the other
  /// tempos next to it: above it when the range rises, below it when it falls. Either way, the
  /// tempos go up towards the top. The chosen section stays chosen.
  Piece addRange(SectionRange range) {
    final added = [
      for (final (place, bpm) in range.newTempos.indexed)
        section.copyWith(
          label: 'Section ${sections.length + 1 + place}',
          bpm: bpm,
        ),
    ];
    final chosen = section.copyWith(bpm: range.from);
    final above = range.isFalling ? <Section>[] : added.reversed.toList();
    final below = range.isFalling ? added : <Section>[];
    return _with([
      ...sections.take(selected),
      ...above,
      chosen,
      ...below,
      ...sections.skip(selected + 1),
    ], selected + above.length);
  }

  /// Removes the chosen section, and chooses the one that takes its place. The last one stays.
  Piece removeSection() {
    if (sections.length == 1) return this;
    final left = [...sections]..removeAt(selected);
    return _with(left, selected.clamp(0, left.length - 1));
  }

  /// Moves the chosen section up or down by this many places, as far as there are any.
  Piece moveSection(int places) {
    final place = (selected + places).clamp(0, sections.length - 1);
    return _with(
      [...sections]
        ..removeAt(selected)
        ..insert(place, section),
      place,
    );
  }

  Piece _with(List<Section> sections, int selected) =>
      Piece(name: name, sections: sections, selected: selected);
}

extension PolyrhythmWords on Polyrhythm {
  /// As it is written: 3:2 for three main clicks against two.
  String get ratio => '$main:$secondary';
}

extension SectionEdits on Section {
  Section copyWith({
    String? label,
    int? bpm,
    int? timeTop,
    int? timeBottom,
    List<bool>? accents,
    List<Note>? notes,
    bool? isCustom,
  }) => Section(
    label: label ?? this.label,
    bpm: bpm ?? this.bpm,
    timeTop: timeTop ?? this.timeTop,
    timeBottom: timeBottom ?? this.timeBottom,
    accents: accents ?? this.accents,
    notes: notes ?? this.notes,
    isCustom: isCustom ?? this.isCustom,
    polyrhythm: polyrhythm,
  );

  /// Without a ratio, the notes play again.
  Section withPolyrhythm(Polyrhythm? polyrhythm) => Section(
    label: label,
    bpm: bpm,
    timeTop: timeTop,
    timeBottom: timeBottom,
    accents: accents,
    notes: notes,
    isCustom: isCustom,
    polyrhythm: polyrhythm,
  );
}
