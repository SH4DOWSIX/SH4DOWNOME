import 'dart:convert';

import '../engine/engine.dart';
import 'first_section.dart';
import 'library.dart';
import 'piece.dart';
import 'piece_file.dart';
import 'qt_notes.dart';

/// Reads the pieces of the Qt app, from any of its versions. `docs/CURRENT_BEHAVIOUR.md` describes
/// the file. What cannot be read or played is left out and named.
///
/// Throws a [FormatException] if it is not such a file.
ReadPieces readQtFile(String text, Engine engine) {
  final json = jsonDecode(text);
  if (json is Map<String, Object?>) {
    // Before there were custom patterns, the pieces were at the top.
    final pieces = json.containsKey('presets') ? json['presets'] : json;
    if (pieces is Map<String, Object?>) {
      return _Reader(engine).read(pieces, json['customPatterns']);
    }
  }
  throw const FormatException('Not a file with pieces');
}

class _Reader {
  _Reader(this._engine);

  /// The other categories are not used, because some versions saved any number for them.
  static const _customCategory = 3;

  final Engine _engine;
  final _unreadable = <String>[];
  final _patterns = <String, SavedPattern>{};

  ReadPieces read(Map<String, Object?> json, Object? patterns) {
    if (patterns is List<Object?>) patterns.forEach(_pattern);
    final pieces = [
      for (final MapEntry(key: name, value: piece) in json.entries)
        if (piece case {'sections': final List<Object?> sections})
          if (name.trim().isNotEmpty) ?_piece(name, sections),
    ];
    return ReadPieces(
      pieces: pieces,
      patterns: _patterns.values.toList(),
      unreadable: _unreadable,
    );
  }

  Piece? _piece(String name, List<Object?> json) {
    if (json.isEmpty) return Piece(name: name, sections: const [firstSection]);
    final sections = <Section>[];
    for (final (index, json) in json.indexed) {
      final section = _section(json, 'Section ${index + 1}');
      if (section == null) {
        _unreadable.add('$name, section ${index + 1}');
      } else {
        sections.add(section);
      }
    }
    return sections.isEmpty ? null : Piece(name: name, sections: sections);
  }

  /// Null if it cannot be read or played.
  Section? _section(Object? json, String usualLabel) {
    if (json case {
      'tempo': final num tempo,
      'numerator': final int top,
      'denominator': final int bottom,
    }) {
      final label = json['label'];
      final pattern = json['subdivisionPattern'];
      Section? section(List<Note> notes, {required bool isCustom}) {
        final old = Section(
          label: label is String ? label : usualLabel,
          bpm: tempo.round().clamp(Engine.slowestTempo, Engine.fastestTempo),
          timeTop: top,
          timeBottom: bottom,
          accents: _accents(json['accents'], top),
          notes: notes,
          isCustom: isCustom,
          polyrhythm: json['hasPolyrhythm'] == true
              ? _polyrhythm(json['polyrhythm'])
              : null,
        );
        // The Qt app counted a quarter-note beat in every simple time signature.
        final section = readOldSection(_engine, old);
        return section != null && _engine.canPlay(section) ? section : null;
      }

      if (pattern case {'category': _customCategory}) {
        _pattern(pattern);
        return section(
          // The older pattern editor named its notes as in simple time.
          readQtNotes(pattern, isCompound: false),
          isCustom: true,
        );
      }
      // The Qt app's compound time: dotted-quarter beats, over 8 only.
      final isCompound = bottom == 8 && _engine.isCompound(top, bottom);
      final notes = readQtNotes(pattern, isCompound: isCompound);
      final repaired = isCompound ? repairCompoundNotes(notes) : null;
      return section(notes, isCustom: false) ??
          (repaired == null ? null : section(repaired, isCustom: false)) ??
          // The Qt app repeats what does not fill a beat at its own length.
          section(repaired ?? notes, isCustom: true);
    }
    return null;
  }

  void _pattern(Object? json) {
    if (json case {'name': final String name, 'pulses': [_, ...]}) {
      final old = readQtNotes(json, isCompound: false);
      // Kept without a time signature, so its notes are read as in 4/4.
      final read = readOldSection(
        _engine,
        firstSection.copyWith(notes: old, isCustom: true),
      );
      if (read == null) return;
      _patterns.putIfAbsent(
        name,
        () => SavedPattern(name: name, notes: read.notes),
      );
    }
  }
}

List<bool> _accents(Object? json, int beats) {
  final accents = json is List<Object?> ? json : const <Object?>[];
  // As the Qt app does without any.
  if (accents.isEmpty) return [for (var i = 0; i < beats; i++) i == 0];
  return [
    for (var i = 0; i < beats; i++) i < accents.length && accents[i] == true,
  ];
}

/// Files that do not say so are from when a ratio was always for the whole bar.
Polyrhythm _polyrhythm(Object? json) {
  final ratio = json is Map<String, Object?> ? json : const <String, Object?>{};
  int beats(String name, int usual) => switch (ratio[name]) {
    final int beats => beats,
    _ => usual,
  };
  return Polyrhythm(
    main: beats('primaryBeats', 3),
    secondary: beats('secondaryBeats', 2),
    isPerBeat: ratio['perBeat'] == true,
  );
}
