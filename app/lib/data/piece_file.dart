import 'dart:convert';

import '../engine/engine.dart';
import 'first_section.dart';
import 'library.dart';
import 'piece.dart';

/// The app's own file format. Raise the version when older apps could not read it any more.
///
/// Version 1, before 5.0.1, counted a quarter-note beat in every simple time signature, and only
/// time signatures over 8 as compound. Its sections are read through [Engine.readOldSection].
const _version = 2;
const _oldBeats = 1;

String writePieceFile(Library library) =>
    _write(library.pieces, library.patterns, openName: library.piece.name);

/// The same file, with some of the pieces, and no piece that is open. [readPieceFile] reads it.
String writeExportFile(List<Piece> pieces, List<SavedPattern> patterns) =>
    _write(pieces, patterns);

String _write(
  List<Piece> pieces,
  List<SavedPattern> patterns, {
  String? openName,
}) => jsonEncode({
  'version': _version,
  'open': ?openName,
  'pieces': [
    for (final piece in pieces)
      {
        'name': piece.name,
        'selected': piece.selected,
        'sections': [for (final section in piece.sections) _section(section)],
      },
  ],
  'patterns': [
    for (final pattern in patterns)
      {'name': pattern.name, 'notes': pattern.notes.map(_note).toList()},
  ],
});

Map<String, Object?> _section(Section section) => {
  'label': section.label,
  'bpm': section.bpm,
  'time': [section.timeTop, section.timeBottom],
  'accents': section.accents,
  'notes': section.notes.map(_note).toList(),
  'custom': section.isCustom,
  if (section.polyrhythm case final ratio?)
    'polyrhythm': {
      'main': ratio.main,
      'secondary': ratio.secondary,
      'perBeat': ratio.isPerBeat,
    },
};

Map<String, Object?> _note(Note note) => {
  'value': note.value.name,
  if (note.isDotted) 'dotted': true,
  'tuplet': ?note.tuplet,
  if (note.stroke != Stroke.normal) 'stroke': note.stroke.name,
};

/// Reads what [writePieceFile] wrote. What cannot be read or played is left out and named.
///
/// Throws a [FormatException] if it is not such a file, or one from a newer version of the app.
ReadPieces readPieceFile(String text, Engine engine) {
  final json = jsonDecode(text);
  if (json case {
    'version': final int version && (_version || _oldBeats),
    'pieces': final List<Object?> pieces,
    'patterns': final List<Object?> patterns,
  }) {
    return _Reader(
      engine,
      hasOldBeats: version == _oldBeats,
    ).read(pieces, patterns, json['open']);
  }
  throw const FormatException('Not a file with pieces that this app can read');
}

class _Reader {
  _Reader(this._engine, {required this.hasOldBeats});

  final Engine _engine;
  final bool hasOldBeats;
  final _unreadable = <String>[];

  /// Written for the beat of its time signature, if it was not.
  Section? _beatsOf(Section? section) {
    if (section == null || !hasOldBeats) return section;
    return readOldSection(_engine, section);
  }

  ReadPieces read(
    List<Object?> pieces,
    List<Object?> patterns,
    Object? openName,
  ) => ReadPieces(
    pieces: pieces.map(_piece).nonNulls.toList(),
    patterns: patterns.map(_pattern).nonNulls.toList(),
    unreadable: _unreadable,
    openName: openName is String ? openName : null,
  );

  Piece? _piece(Object? json) {
    if (json case {
      'name': final String name,
      'sections': final List<Object?> all,
    }) {
      final sections = <Section>[];
      for (final (index, json) in all.indexed) {
        final section = _beatsOf(_readSection(json));
        if (section != null && _engine.canPlay(section)) {
          sections.add(section);
        } else {
          _unreadable.add('$name, section ${index + 1}');
        }
      }
      if (sections.isEmpty) return null;
      final selected = json['selected'];
      return Piece(
        name: name,
        sections: sections,
        selected: selected is int ? selected.clamp(0, sections.length - 1) : 0,
      );
    }
    _unreadable.add('a piece without a name');
    return null;
  }

  SavedPattern? _pattern(Object? json) {
    if (json case {
      'name': final String name,
      'notes': final List<Object?> all,
    }) {
      // A pattern is not kept with a time signature. Its notes are read as in 4/4, where only
      // their tuplets may be written differently now.
      final read = _beatsOf(switch (_readNotes(all)) {
        final notes? => firstSection.copyWith(notes: notes, isCustom: true),
        null => null,
      });
      if (read != null && _engine.canPlay(read)) {
        return SavedPattern(name: name, notes: read.notes);
      }
      _unreadable.add('the pattern $name');
      return null;
    }
    _unreadable.add('a pattern without a name');
    return null;
  }
}

Section? _readSection(Object? json) {
  if (json case {
    'label': final String label,
    'bpm': final int bpm,
    'time': [final int timeTop, final int timeBottom],
    'accents': final List<Object?> accents,
    'notes': final List<Object?> all,
    'custom': final bool isCustom,
  }) {
    final notes = _readNotes(all);
    final ratio = json['polyrhythm'];
    final polyrhythm = _readPolyrhythm(ratio);
    if (notes == null || (ratio != null && polyrhythm == null)) return null;
    return Section(
      label: label,
      bpm: bpm,
      timeTop: timeTop,
      timeBottom: timeBottom,
      accents: [for (final accent in accents) accent == true],
      notes: notes,
      isCustom: isCustom,
      polyrhythm: polyrhythm,
    );
  }
  return null;
}

/// A section saved with the old beats, written for the beat of its time signature, or null if it
/// cannot be played either way. See [Engine.readOldSection].
Section? readOldSection(Engine engine, Section section) {
  try {
    return engine.readOldSection(section).section;
  } on Object {
    // The engine says why as a text, which is not an exception.
    return null;
  }
}

Polyrhythm? _readPolyrhythm(Object? json) => switch (json) {
  {
    'main': final int main,
    'secondary': final int secondary,
    'perBeat': final bool isPerBeat,
  } =>
    Polyrhythm(main: main, secondary: secondary, isPerBeat: isPerBeat),
  _ => null,
};

/// All of them, or none if one cannot be read.
List<Note>? _readNotes(List<Object?> json) {
  final notes = json.map(_readNote).nonNulls.toList();
  return notes.length == json.length ? notes : null;
}

Note? _readNote(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final value = NoteValue.values.asNameMap()[json['value']];
  final stroke = Stroke.values.asNameMap()[json['stroke'] ?? 'normal'];
  final tuplet = json['tuplet'];
  if (value == null || stroke == null || tuplet is! int?) return null;
  return Note(
    value: value,
    isDotted: json['dotted'] == true,
    tuplet: tuplet,
    stroke: stroke,
  );
}
