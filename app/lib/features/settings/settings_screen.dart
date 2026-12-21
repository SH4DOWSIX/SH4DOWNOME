import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings.dart';
import '../../data/settings_editor.dart';
import '../../engine/engine.dart';
import '../../shared/controls/setting_row.dart';
import '../../shared/controls/sheet.dart';
import 'accent_colour_screen.dart';
import 'accent_row.dart';
import 'choice_screens.dart';

/// Sound, look and the Beat Window. Changes are heard and seen straight away, and X puts back what
/// there was.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

enum _Page { settings, sound, wording, accent }

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Android has no windows.
  bool get _hasWindows => defaultTargetPlatform == TargetPlatform.windows;
  static const _onlyHere = 'Windows only';

  /// What X puts back.
  late final Settings _before;
  late final bool _hadBeatWindow;

  var _page = _Page.settings;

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

  @override
  Widget build(BuildContext context) {
    void back() => _show(_Page.settings);
    return switch (_page) {
      _Page.settings => _settings(),
      _Page.sound => SoundScreen(onClose: back),
      _Page.wording => WordingScreen(onClose: back),
      _Page.accent => AccentColourScreen(onClose: back),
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
  ];

  List<Widget> _beatWindow(Settings settings) => [
    const SettingsHeading('Beat Window'),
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
}
