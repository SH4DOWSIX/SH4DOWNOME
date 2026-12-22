import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'library.dart';
import 'piece_file.dart';
import 'qt_file.dart';

/// The files that pieces are exported to and imported from, wherever the user chooses.
abstract interface class PieceFiles {
  /// Asks where to save, and saves the text there. The name is given without its extension. False
  /// if no place was chosen. Throws if it could not be saved.
  Future<bool> save(String text, {required String suggestedName});

  /// Asks for a file, and gives what is in it. Null if none was chosen. Throws if it could not be
  /// read.
  Future<String?> open();
}

/// Tests put another in its place.
final pieceFilesProvider = Provider<PieceFiles>(
  (ref) => Platform.isAndroid ? const AndroidFiles() : const ChosenFiles(),
);

const _extension = 'json';

/// Chosen with the system's own file dialogs.
class ChosenFiles implements PieceFiles {
  const ChosenFiles();

  static const _types = [
    XTypeGroup(label: 'SH4DOWNOME', extensions: [_extension]),
  ];

  @override
  Future<bool> save(String text, {required String suggestedName}) async {
    final place = await getSaveLocation(
      suggestedName: '$suggestedName.$_extension',
      acceptedTypeGroups: _types,
    );
    if (place == null) return false;
    // The dialog leaves it out when the name is typed without it.
    final path = place.path.toLowerCase().endsWith('.$_extension')
        ? place.path
        : '${place.path}.$_extension';
    await File(path).writeAsString(text, flush: true);
    return true;
  }

  @override
  Future<String?> open() async {
    final file = await openFile(acceptedTypeGroups: _types);
    return file?.readAsString();
  }
}

/// Chosen with Android's own screens. `file_selector` cannot ask where to save there, so `SaveTo.kt`
/// does.
class AndroidFiles implements PieceFiles {
  const AndroidFiles();

  static const _channel = MethodChannel('sh4downome/files');

  @override
  Future<bool> save(String text, {required String suggestedName}) async =>
      await _channel.invokeMethod<bool>('save', {
        'name': '$suggestedName.$_extension',
        'text': text,
      }) ??
      false;

  /// Any file, as a backup of the Qt app, or a file that came through another app, may not be
  /// known as JSON there. A file without pieces is said to be one.
  @override
  Future<String?> open() async {
    final file = await openFile();
    return file?.readAsString();
  }
}

/// Reads pieces exported by this app, or by the Qt app, whose backups are like its `presets.json`.
///
/// Throws a [FormatException] if it is neither.
ReadPieces readExportedPieces(String text, Engine engine) {
  try {
    return readPieceFile(text, engine);
  } on FormatException {
    return readQtFile(text, engine);
  }
}
