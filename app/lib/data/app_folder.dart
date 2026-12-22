import 'dart:io';

/// Where the app keeps its files: the folder of the Qt app, whose own files are never changed.
class AppFolder {
  AppFolder(this.directory);

  /// The folder of the Qt app on Windows. On Android, the app's own folder, which the activity
  /// gives as the first of the [arguments] of `main`.
  factory AppFolder.ofUser(List<String> arguments) => AppFolder(
    Directory(
      Platform.isAndroid
          ? arguments.first
          : '${Platform.environment['APPDATA']}/SH4DOWSIX/SH4DOWNOME',
    ),
  );

  final Directory directory;

  File file(String name) => File('${directory.path}/$name');

  /// Writes the file next to the old one first, so that a full disk or a power cut leaves the old
  /// one. Throws if it could not be written.
  Future<void> write(String name, String text) async {
    await directory.create(recursive: true);
    final written = file('$name.new');
    await written.writeAsString(text, flush: true);
    await written.rename(file(name).path);
  }

  /// Copies a file that could not be read, because the next save would lose what is in it. Says
  /// where it is.
  Future<String> keep(String name) async {
    final time = DateTime.now().toIso8601String().replaceAll(':', '.');
    final dot = name.lastIndexOf('.');
    final kept = '${name.substring(0, dot)} before $time${name.substring(dot)}';
    try {
      await file(name).copy(file(kept).path);
      return 'The file is kept as $kept';
    } on FileSystemException {
      return 'The file could not be copied';
    }
  }
}
