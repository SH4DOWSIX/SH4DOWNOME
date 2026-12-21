import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'first_section.dart';
import 'library.dart';
import 'library_store.dart';
import 'piece.dart';

/// Set where the app starts.
final loadedLibraryProvider = Provider<LoadedLibrary>(
  (ref) => throw StateError('The pieces have not been loaded'),
);

/// Set where the app starts.
final libraryStoreProvider = Provider<LibraryStore>(
  (ref) => throw StateError('There is no place to save to'),
);

/// All pieces and patterns. [librarySaverProvider] saves every change.
final libraryProvider = NotifierProvider<LibraryEditor, Library>(
  LibraryEditor.new,
);

class LibraryEditor extends Notifier<Library> {
  @override
  Library build() => ref.watch(loadedLibraryProvider).library;

  /// Puts this in place of the open piece.
  void replacePiece(Piece piece) => state = state.replacePiece(piece);

  /// Playback goes on with this piece from the next bar.
  void openPiece(int index) {
    if (index != state.openIndex) _play(state.openPiece(index));
  }

  /// Opens a new piece with this name, which has to be free.
  void addPiece(String name) =>
      _play(state.addPiece(Piece(name: name, sections: const [firstSection])));

  /// The new name has to be free.
  void renamePiece(int index, String name) =>
      state = state.renamePiece(index, name);

  void deletePiece(int index) {
    final wasOpen = index == state.openIndex;
    final left = state.removePiece(index);
    if (wasOpen) {
      _play(left);
    } else {
      state = left;
    }
  }

  /// Adds a pattern, or puts it in place of the one at [index]. The chosen section already plays
  /// it, and the other sections of the open piece that played the old one play it from now on.
  void savePattern(SavedPattern pattern, {int? index}) =>
      state = state.savePattern(pattern, index: index);

  void deletePattern(int index) => state = state.removePattern(index);

  void _play(Library library) {
    state = library;
    ref.read(engineProvider).changeSection(library.piece.section);
  }
}

/// What is wrong with loading or saving, if anything.
final libraryProblemProvider = NotifierProvider<LibraryProblem, String?>(
  LibraryProblem.new,
);

class LibraryProblem extends Notifier<String?> {
  static const _notSaved = 'Your pieces could not be saved';

  @override
  String? build() => ref.watch(loadedLibraryProvider).problem;

  void _showSaved({required bool isSaved}) {
    if (!isSaved) {
      state = _notSaved;
    } else if (state == _notSaved) {
      state = null;
    }
  }
}

/// Saves for as long as someone listens to it.
final librarySaverProvider = Provider<LibrarySaver>((ref) {
  final saver = LibrarySaver._(ref);
  ref.listen(libraryProvider, (_, _) => saver._saveSoon());
  ref.onDispose(() => saver._soon?.cancel());
  return saver;
});

class LibrarySaver {
  LibrarySaver._(this._ref);

  /// Dragging the tempo makes many changes in a row.
  static const _delay = Duration(milliseconds: 500);

  final Ref _ref;
  Timer? _soon;

  /// The saving that is going on. The next one waits for it.
  Future<void> _last = Future.value();

  void _saveSoon() {
    _soon?.cancel();
    _soon = Timer(_delay, () => unawaited(_save()));
  }

  /// Returns when everything is saved.
  Future<void> finish() async {
    if (_soon?.isActive ?? false) {
      _soon?.cancel();
      await _save();
    }
    await _last;
  }

  Future<void> _save() {
    final library = _ref.read(libraryProvider);
    final store = _ref.read(libraryStoreProvider);
    return _last = _last.then((_) async {
      var isSaved = true;
      try {
        await store.save(library);
      } on Exception {
        isSaved = false;
      }
      if (!_ref.mounted) return;
      _ref.read(libraryProblemProvider.notifier)._showSaved(isSaved: isSaved);
    });
  }
}
