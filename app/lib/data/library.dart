import '../engine/engine.dart';
import 'first_section.dart';
import 'piece.dart';

/// Everything the user has made. It never changes: edits give a new one.
class Library {
  const Library({
    required this.pieces,
    this.openIndex = 0,
    this.patterns = const [],
  });

  /// What the app starts with when there is nothing yet.
  static const empty = Library(
    pieces: [
      Piece(name: 'New piece', sections: [firstSection]),
    ],
  );

  /// At least one, each with a name of its own.
  final List<Piece> pieces;

  /// The place of the open piece in [pieces].
  final int openIndex;

  /// The custom patterns to choose from, each with a name of its own.
  final List<SavedPattern> patterns;

  Piece get piece => pieces[openIndex];

  Set<String> get names => {for (final piece in pieces) piece.name};

  Set<String> get patternNames => {
    for (final pattern in patterns) pattern.name,
  };

  /// The places in [pieces] of those with this text in their name, in the order of the alphabet.
  List<int> search(String text) {
    final wanted = text.trim().toLowerCase();
    final names = [for (final piece in pieces) piece.name.toLowerCase()];
    return [
      for (final (index, name) in names.indexed)
        if (name.contains(wanted)) index,
    ]..sort((a, b) => names[a].compareTo(names[b]));
  }

  Library openPiece(int index) => _with(pieces, index);

  /// Adds this piece, and opens it.
  Library addPiece(Piece piece) => _with([...pieces, piece], pieces.length);

  Library renamePiece(int index, String name) =>
      _with([...pieces]..[index] = pieces[index].rename(name), openIndex);

  /// Removes a piece. If it was open, the first in the alphabet opens, as in the Qt app. There is
  /// always a piece: after the last one comes a new one.
  Library removePiece(int index) {
    final left = [...pieces]..removeAt(index);
    if (left.isEmpty) return _with(empty.pieces, 0);
    if (index == openIndex) {
      final library = _with(left, 0);
      return library.openPiece(library.search('').first);
    }
    return _with(left, index < openIndex ? openIndex - 1 : openIndex);
  }

  /// Puts this in place of the open piece.
  Library replacePiece(Piece piece) =>
      _with([...pieces]..[openIndex] = piece, openIndex);

  /// Adds these pieces. Each takes the place of the one with its name, if there is one. Of the
  /// patterns, those with a name that is free are added, as in the Qt app.
  Library importPieces(List<Piece> imported, List<SavedPattern> patterns) {
    final all = [...pieces];
    final places = {
      for (final (index, piece) in all.indexed) piece.name: index,
    };
    for (final piece in imported) {
      final place = places[piece.name];
      if (place == null) {
        places[piece.name] = all.length;
        all.add(piece);
      } else {
        all[place] = piece;
      }
    }
    final names = patternNames;
    return Library(
      pieces: all,
      openIndex: openIndex,
      patterns: [
        ...this.patterns,
        for (final pattern in patterns)
          if (names.add(pattern.name)) pattern,
      ],
    );
  }

  /// Adds a pattern, or puts it in place of the one at [index]. Sections of the open piece that
  /// played the one it replaces play the new one, as in the Qt app.
  Library savePattern(SavedPattern pattern, {int? index}) {
    if (index == null) return _withPatterns([...patterns, pattern]);
    final old = patterns[index].notes;
    return Library(
      pieces: [...pieces]
        ..[openIndex] = piece.changePattern(old, pattern.notes),
      openIndex: openIndex,
      patterns: [...patterns]..[index] = pattern,
    );
  }

  /// Sections that use it keep their notes.
  Library removePattern(int index) =>
      _withPatterns([...patterns]..removeAt(index));

  Library _withPatterns(List<SavedPattern> patterns) =>
      Library(pieces: pieces, openIndex: openIndex, patterns: patterns);

  Library _with(List<Piece> pieces, int openIndex) =>
      Library(pieces: pieces, openIndex: openIndex, patterns: patterns);
}

/// A custom pattern with its name.
class SavedPattern {
  const SavedPattern({required this.name, required this.notes});

  final String name;

  /// At least one.
  final List<Note> notes;
}

/// What was found in a file.
class ReadPieces {
  const ReadPieces({
    required this.pieces,
    required this.patterns,
    required this.unreadable,
    this.openName,
  });

  final List<Piece> pieces;
  final List<SavedPattern> patterns;

  /// The names of what is missing here because it could not be read.
  final List<String> unreadable;

  /// The piece that was open.
  final String? openName;

  /// Names what could not be read, if anything.
  String? get whatIsMissing => switch (unreadable) {
    [] => null,
    [final name] => 'Could not be read: $name',
    [final name, ...final others] =>
      'Could not be read: $name, and ${others.length} more',
  };

  Library get library {
    if (pieces.isEmpty) {
      return Library(pieces: Library.empty.pieces, patterns: patterns);
    }
    final open = pieces.indexWhere((piece) => piece.name == openName);
    return Library(
      pieces: pieces,
      openIndex: open < 0 ? 0 : open,
      patterns: patterns,
    );
  }
}
