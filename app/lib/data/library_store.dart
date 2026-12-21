import 'dart:io';

import '../engine/engine.dart';
import 'app_folder.dart';
import 'library.dart';
import 'piece_file.dart';
import 'qt_file.dart';

/// Where the pieces are kept while the app is closed.
abstract interface class LibraryStore {
  /// Throws if they could not be saved. Then what was saved before is still there.
  Future<void> save(Library library);
}

/// Keeps the pieces in a file next to that of the Qt app, which is never changed.
class LibraryFolder implements LibraryStore {
  LibraryFolder(this._folder);

  static const _fileName = 'pieces.json';
  static const _qtFileName = 'presets.json';

  final AppFolder _folder;

  /// The saved pieces. The first time, those of the Qt app. Never throws, but says what is wrong.
  Future<LoadedLibrary> load(Engine engine) async {
    final saved = _folder.file(_fileName);
    if (saved.existsSync()) {
      final loaded = await _read(saved, readPieceFile, engine);
      if (loaded.problem == null) return loaded;
      // The next save would lose what could not be read.
      final kept = await _folder.keep(_fileName);
      return LoadedLibrary(loaded.library, '${loaded.problem}. $kept');
    }
    final old = _folder.file(_qtFileName);
    if (old.existsSync()) return _read(old, readQtFile, engine);
    return const LoadedLibrary(Library.empty);
  }

  Future<LoadedLibrary> _read(
    File file,
    ReadPieces Function(String, Engine) read,
    Engine engine,
  ) async {
    try {
      final found = read(await file.readAsString(), engine);
      return LoadedLibrary(found.library, _whatIsMissing(found.unreadable));
    } on Exception {
      return const LoadedLibrary(
        Library.empty,
        'Your pieces could not be read',
      );
    }
  }

  static String? _whatIsMissing(List<String> unreadable) =>
      switch (unreadable) {
        [] => null,
        [final name] => 'Could not be read: $name',
        [final name, ...final others] =>
          'Could not be read: $name, and ${others.length} more',
      };

  @override
  Future<void> save(Library library) =>
      _folder.write(_fileName, writePieceFile(library));
}

class LoadedLibrary {
  const LoadedLibrary(this.library, [this.problem]);

  final Library library;

  /// What the user should know, such as what could not be read.
  final String? problem;
}
