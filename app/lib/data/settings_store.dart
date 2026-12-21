import 'app_folder.dart';
import 'settings.dart';
import 'settings_file.dart';

/// Where the settings are kept while the app is closed.
abstract interface class SettingsStore {
  /// Throws if they could not be saved. Then what was saved before is still there.
  Future<void> save(Settings settings);
}

/// Keeps the settings in a file next to that of the Qt app, which is never changed.
class SettingsFolder implements SettingsStore {
  SettingsFolder(this._folder);

  static const _fileName = 'settings.json';
  static const _qtFileName = 'settings.ini';

  final AppFolder _folder;

  /// The saved settings. The first time, those of the Qt app. Never throws, but says what is
  /// wrong.
  Future<LoadedSettings> load() async {
    final saved = _folder.file(_fileName);
    final old = _folder.file(_qtFileName);
    try {
      if (saved.existsSync()) {
        return LoadedSettings(readSettingsFile(await saved.readAsString()));
      }
      if (old.existsSync()) {
        return LoadedSettings(readQtSettings(await old.readAsString()));
      }
    } on Exception {
      if (!saved.existsSync()) {
        return const LoadedSettings(
          Settings(),
          'Your settings could not be read',
        );
      }
      final kept = await _folder.keep(_fileName);
      return LoadedSettings(
        const Settings(),
        'Your settings could not be read. $kept',
      );
    }
    return const LoadedSettings(Settings());
  }

  @override
  Future<void> save(Settings settings) =>
      _folder.write(_fileName, writeSettingsFile(settings));
}

class LoadedSettings {
  const LoadedSettings(this.settings, [this.problem]);

  final Settings settings;

  /// What the user should know, such as that they could not be read.
  final String? problem;
}
