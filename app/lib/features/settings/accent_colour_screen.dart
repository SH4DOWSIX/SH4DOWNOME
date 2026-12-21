import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings.dart';
import '../../data/settings_editor.dart';
import '../../shared/controls/setting_row.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/controls/text_entry.dart';
import '../../shared/theme.dart';

/// Makes an accent colour of one's own. The app shows it straight away. X puts back the one from
/// before.
class AccentColourScreen extends ConsumerStatefulWidget {
  const AccentColourScreen({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<AccentColourScreen> createState() => _AccentColourScreenState();
}

class _AccentColourScreenState extends ConsumerState<AccentColourScreen> {
  static const _mostHue = 359;
  static const _mostShare = 100;
  static const _labelWidth = 114.0;

  late final Color _before;
  final _code = TextEditingController();

  /// Kept as whole numbers, so that a grey keeps its hue while the strength is 0.
  late int _hue;
  late int _strength;
  late int _brightness;

  @override
  void initState() {
    super.initState();
    _before = ref.read(settingsProvider).accent;
    _takeFrom(_before);
    _code.text = colourCode(_before);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _takeFrom(Color colour) {
    final hsv = HSVColor.fromColor(colour);
    _hue = hsv.hue.round() % (_mostHue + 1);
    _strength = (hsv.saturation * _mostShare).round();
    _brightness = (hsv.value * _mostShare).round();
  }

  Color get _colour => HSVColor.fromAHSV(
    1,
    _hue.toDouble(),
    _strength / _mostShare,
    _brightness / _mostShare,
  ).toColor();

  void _change({int? hue, int? strength, int? brightness}) {
    setState(() {
      _hue = hue ?? _hue;
      _strength = strength ?? _strength;
      _brightness = brightness ?? _brightness;
    });
    final colour = _colour;
    _code.text = colourCode(colour);
    ref.read(settingsProvider.notifier).changeAccent(colour);
  }

  void _type(String code) {
    final colour = colourOf(code);
    if (colour == null) return;
    setState(() => _takeFrom(colour));
    ref.read(settingsProvider.notifier).changeAccent(colour);
  }

  void _putBack() {
    ref.read(settingsProvider.notifier).changeAccent(_before);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = ref.watch(settingsProvider.select((s) => s.accent));
    return Sheet(
      title: 'Accent colour',
      onClose: _putBack,
      onDone: widget.onClose,
      child: SheetContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),
            Container(height: 110, color: accent),
            const SizedBox(height: 12),
            _slider('Colour', _hue, _mostHue, (hue) => _change(hue: hue)),
            _slider(
              'Strength',
              _strength,
              _mostShare,
              (strength) => _change(strength: strength),
            ),
            _slider(
              'Brightness',
              _brightness,
              _mostShare,
              (brightness) => _change(brightness: brightness),
            ),
            SettingRow(label: 'Code', child: _CodeField(_code, _type)),
          ],
        ),
      ),
    );
  }

  Widget _slider(String label, int value, int max, ValueChanged<int> to) =>
      SliderRow(
        label: label,
        value: value,
        max: max,
        labelWidth: _labelWidth,
        showsValue: false,
        onChanged: to,
      );
}

class _CodeField extends StatelessWidget {
  const _CodeField(this.controller, this.onChanged);

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(border: Border.all(color: AppColors.light)),
      child: TextEntry(
        controller: controller,
        label: 'Colour code',
        fontSize: 16,
        onChanged: onChanged,
      ),
    );
  }
}
