import 'dart:io';

import '../engine/engine.dart';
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

  /// The folder of the Qt app on Windows.
  factory LibraryFolder.ofUser() => LibraryFolder(
    Directory('${Platform.environment['APPDATA']}/SH4DOWSIX/SH4DOWNOME'),
  );

  static const _fileName = 'pieces.json';
  static const _qtFileName = 'presets.json';

  final Directory _folder;

  File _file(String name) => File('${_folder.path}/$name');

  /// The saved pieces. The first time, those of the Qt app. Never throws, but says what is wrong.
  Future<LoadedLibrary> load(Engine engine) async {
    final saved = _file(_fileName);
    if (saved.existsSync()) {
      final loaded = await _read(saved, readPieceFile, engine);
      if (loaded.problem == null) return loaded;
      // The next save would lose what could not be read.
      final kept = await _keep(saved);
      return LoadedLibrary(loaded.library, '${loaded.problem}. $kept');
    }
    final old = _file(_qtFileName);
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

  Future<String> _keep(File file) async {
    final time = DateTime.now().toIso8601String().replaceAll(':', '.');
    final name = 'pieces before $time.json';
    try {
      await file.copy(_file(name).path);
      return 'The file is kept as $name';
    } on FileSystemException {
      return 'The file could not be copied';
    }
  }

  @override
  Future<void> save(Library library) async {
    await _folder.create(recursive: true);
    // Written next to it first, so that a full disk or a power cut leaves the old one.
    final written = _file('$_fileName.new');
    await written.writeAsString(writePieceFile(library), flush: true);
    await written.rename(_file(_fileName).path);
  }
}

class LoadedLibrary {
  const LoadedLibrary(this.library, [this.problem]);

  final Library library;

  /// What the user should know, such as what could not be read.
  final String? problem;
}
