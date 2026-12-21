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

  /// Puts this in place of the open piece.
  Library replacePiece(Piece piece) => Library(
    pieces: [...pieces]..[openIndex] = piece,
    openIndex: openIndex,
    patterns: patterns,
  );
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
