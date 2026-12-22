import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library.dart';
import '../../data/piece_files.dart';
import '../../data/settings.dart';
import '../../data/settings_editor.dart';
import '../../data/updates.dart';
import '../../engine/engine.dart';
import '../../shared/controls/setting_row.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/window_frame.dart';
import '../../shared/style_screen.dart';
import 'accent_colour_screen.dart';
import 'accent_row.dart';
import 'choice_screens.dart';
import 'export_screen.dart';
import 'import_screen.dart';
import 'shortcuts_screen.dart';

/// Sound, look and the Beat Window with its styles, the keyboard shortcuts, the way to export and import
/// pieces, and to check for a newer version. Changes to settings are heard and seen straight away, and X puts back what there was. Imported pieces
/// stay.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

enum _Page {
  settings,
  sound,
  wording,
  accent,
  style,
  polyrhythmStyle,
  shortcuts,
  export,
  import,
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Android has no windows.
  bool get _hasWindows => defaultTargetPlatform == TargetPlatform.windows;
  static const _onlyHere = 'Windows only';

  /// What X puts back.
  late final Settings _before;
  late final bool _hadBeatWindow;

  var _page = _Page.settings;

  /// What the file chosen to import from holds, and why not more.
  ReadPieces _found = _nothing;
  String? _importProblem;
  static const _nothing = ReadPieces(pieces: [], patterns: [], unreadable: []);

  @override
  void initState() {
    super.initState();
    _before = ref.read(settingsProvider);
    _hadBeatWindow = _hasBeatWindow;
  }

  SettingsEditor get _editor => ref.read(settingsProvider.notifier);

  Engine get _engine => ref.read(engineProvider);

  bool get _hasBeatWindow =>
      ref.read(statusProvider).value?.isBeatWindowOpen ?? false;

  void _putBack() {
    _editor.putBack(_before);
    if (_hasBeatWindow != _hadBeatWindow) _openBeatWindow(_hadBeatWindow);
    widget.onClose();
  }

  void _openBeatWindow(bool isOpen) =>
      isOpen ? _engine.openBeatWindow() : _engine.closeBeatWindow();

  void _show(_Page page) => setState(() => _page = page);

  /// Asks for a file, and shows what it holds. Nothing happens if no file is chosen.
  Future<void> _chooseImport() async {
    final wording = ref.read(wordingProvider);
    ReadPieces found = _nothing;
    String? problem;
    try {
      final text = await ref.read(pieceFilesProvider).open();
      if (text == null) return;
      found = readExportedPieces(text, _engine);
    } on FormatException {
      problem = 'This is not a file with ${wording.manyInText}';
    } on Exception {
      problem = 'The file could not be read';
    }
    if (!mounted) return;
    setState(() {
      _found = found;
      _importProblem = problem;
      _page = _Page.import;
    });
  }

  @override
  Widget build(BuildContext context) {
    void back() => _show(_Page.settings);
    return switch (_page) {
      _Page.settings => _settings(),
      _Page.sound => SoundScreen(onClose: back),
      _Page.wording => WordingScreen(onClose: back),
      _Page.accent => AccentColourScreen(onClose: back),
      _Page.style => StyleScreen(forPolyrhythm: false, onClose: back),
      _Page.polyrhythmStyle => StyleScreen(forPolyrhythm: true, onClose: back),
      _Page.shortcuts => ShortcutsScreen(onClose: back),
      _Page.export => ExportScreen(onClose: back),
      _Page.import => ImportScreen(
        found: _found,
        problem: _importProblem,
        onClose: back,
      ),
    };
  }

  Widget _settings() {
    final settings = ref.watch(settingsProvider);
    return Sheet(
      title: 'Settings',
      onClose: _putBack,
      onDone: widget.onClose,
      child: SheetContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._sound(settings),
            ..._look(settings),
            ..._beatWindow(settings),
            if (_hasWindows) ..._keyboard(),
            ..._yourData(settings),
          ],
        ),
      ),
    );
  }

  List<Widget> _sound(Settings settings) => [
    const SettingsHeading('Sound'),
    LinkRow(
      label: 'Click sound',
      value: soundNames[settings.sound],
      onPressed: () => _show(_Page.sound),
    ),
    SliderRow(
      label: 'Volume',
      value: settings.volumePercent,
      max: Settings.mostVolumePercent,
      onChanged: _editor.changeVolume,
    ),
    SliderRow(
      label: 'Visual sync',
      value: settings.visualSyncMs,
      max: Settings.mostVisualSyncMs,
      unit: 'ms',
      onChanged: _editor.changeVisualSync,
    ),
  ];

  List<Widget> _look(Settings settings) => [
    const SettingsHeading('Look'),
    AccentRow(
      accent: settings.accent,
      onChosen: _editor.changeAccent,
      onOtherPressed: () => _show(_Page.accent),
    ),
    LinkRow(
      label: 'Call them',
      value: settings.wording.many,
      onPressed: () => _show(_Page.wording),
    ),
    if (ref.watch(hasSystemBarsProvider))
      SwitchRow(
        label: 'Full screen',
        explanation: 'Hides the status and navigation bars',
        isOn: settings.isFullScreen,
        onChanged: (isFullScreen) =>
            _editor.showFullScreen(isFullScreen: isFullScreen),
      ),
  ];

  List<Widget> _beatWindow(Settings settings) => [
    const SettingsHeading('Beat Window'),
    LinkRow(
      label: 'Style',
      value: styleNames[settings.style],
      onPressed: () => _show(_Page.style),
    ),
    LinkRow(
      label: 'With a polyrhythm',
      value: styleNames[settings.polyrhythmStyle],
      onPressed: () => _show(_Page.polyrhythmStyle),
    ),
    SwitchRow(
      label: 'Open when playback starts',
      isOn: settings.opensBeatWindow,
      onChanged: (opens) => _editor.changeOpensBeatWindow(opens: opens),
    ),
    if (_hasWindows) ...[
      SwitchRow(
        label: 'Open in its own window',
        explanation: _onlyHere,
        isOn: ref.watch(
          statusProvider.select(
            (status) => status.value?.isBeatWindowOpen ?? false,
          ),
        ),
        onChanged: _openBeatWindow,
      ),
      SwitchRow(
        label: 'Always on top',
        explanation: _onlyHere,
        isOn: settings.isBeatWindowOnTop,
        onChanged: (isOnTop) => _editor.keepBeatWindowOnTop(isOnTop: isOnTop),
      ),
    ],
  ];

  /// Phones seldom have one.
  List<Widget> _keyboard() => [
    const SettingsHeading('Keyboard'),
    LinkRow(label: 'Shortcuts', onPressed: () => _show(_Page.shortcuts)),
  ];

  List<Widget> _yourData(Settings settings) => [
    const SettingsHeading('Your data'),
    LinkRow(
      label: 'Export ${settings.wording.manyInText}',
      onPressed: () => _show(_Page.export),
    ),
    LinkRow(
      label: 'Import ${settings.wording.manyInText}',
      onPressed: () => unawaited(_chooseImport()),
    ),
    LinkRow(
      label: 'Check for updates',
      value: _updateValue(ref.watch(updatesProvider)),
      onPressed: _checkForUpdates,
    ),
  ];

  /// Opens the download page once there is a newer version. Until then, checks again.
  void _checkForUpdates() {
    final updates = ref.read(updatesProvider.notifier);
    unawaited(
      ref.read(updatesProvider) is UpdateAvailable
          ? updates.open()
          : updates.check(),
    );
  }
}

String _updateValue(UpdateState state) => switch (state) {
  NotChecked() => 'Version $appVersion',
  Checking() => 'Checking',
  UpToDate() => 'Up to date, $appVersion',
  CouldNotCheck() => 'Could not check',
  UpdateAvailable(:final release) => '${release.version} available',
};
