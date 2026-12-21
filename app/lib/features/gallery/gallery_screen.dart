import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/setting_row.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/controls/stepper.dart';
import '../../shared/controls/value_slider.dart';
import '../../shared/dial/dial.dart';
import '../../shared/notation/notation.dart';
import '../../shared/theme.dart';
import 'dial_samples.dart';

/// Every shared part on its own, to look at while working on it.
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({required this.barOf, super.key});

  final Bar Function(Section) barOf;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Part('Dial', [
            for (final sample in dialSamples) _SmallDial(sample, barOf),
          ]),
          _Part('Dial with graduations', [
            for (final section in [sixteenths, dialSamples[2].section])
              Dial(
                section: section,
                bar: barOf(section),
                size: DialSize.main.size,
                isGraduated: true,
              ),
          ]),
          _Part('Notation', [
            for (final notes in _rhythms) Notation(notes, height: 60),
          ]),
          _Part('Icons', [
            for (final icon in AppIcons.values)
              IconButton(icon: icon, label: icon.name, onPressed: () {}),
          ]),
          const _Part('Controls', [_Controls()]),
          _Part('Sheet', [
            SizedBox(
              width: 390,
              height: 200,
              child: Sheet(
                title: 'Settings',
                onClose: () {},
                onDone: () {},
                child: const SheetContent(
                  child: SettingRow(label: 'Style', child: Text('Dial')),
                ),
              ),
            ),
          ]),
          _Part('Colours', [
            for (final color in _colors)
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: AppColors.outline),
                ),
              ),
          ]),
        ],
      ),
    );
  }

  static final _rhythms = [
    equalNotes(1, NoteValue.quarter),
    equalNotes(2, NoteValue.eighth),
    equalNotes(4, NoteValue.sixteenth),
    equalNotes(3, NoteValue.eighth, tuplet: 3),
    equalNotes(6, NoteValue.sixteenth, tuplet: 6),
    equalNotes(2, NoteValue.quarter, tuplet: 2),
    [written(NoteValue.eighth, isDotted: true), written(NoteValue.sixteenth)],
    [
      written(NoteValue.thirtySecond),
      written(NoteValue.eighth, isDotted: true),
      written(NoteValue.thirtySecond),
    ],
    [
      written(NoteValue.sixteenth),
      written(NoteValue.eighth),
      written(NoteValue.sixteenth),
    ],
    [written(NoteValue.eighth, stroke: Stroke.rest), written(NoteValue.eighth)],
    for (final value in NoteValue.values) equalNotes(1, value),
    [for (final value in NoteValue.values) written(value, stroke: Stroke.rest)],
  ];

  static const _colors = [
    AppColors.background,
    AppColors.selected,
    AppColors.lines,
    AppColors.outline,
    AppColors.quietText,
    AppColors.light,
    AppColors.accent,
    AppColors.startButton,
  ];
}

class _Part extends StatelessWidget {
  const _Part(this.name, this.children);

  final String name;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: AppText.strong.copyWith(fontSize: 20)),
          const SizedBox(height: 16),
          Wrap(spacing: 28, runSpacing: 28, children: children),
        ],
      ),
    );
  }
}

class _SmallDial extends StatelessWidget {
  const _SmallDial(this.sample, this.barOf);

  static const _size = 270.0;

  final DialSample sample;
  final Bar Function(Section) barOf;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Dial(
              section: sample.section,
              bar: barOf(sample.section),
              size: _size,
              beat: sample.beat,
              note: sample.note,
            ),
            Column(
              children: [
                Text(
                  '${sample.section.bpm}',
                  style: const TextStyle(
                    fontSize: 80,
                    height: .9,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -1.6,
                  ),
                ),
                const SizedBox(height: 5),
                Text(sample.marking, style: AppText.quiet),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(sample.name, style: const TextStyle(fontSize: 18)),
      ],
    );
  }
}

class _Controls extends StatefulWidget {
  const _Controls();

  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  static const _width = 358.0;

  var _bars = 4;
  var _volume = 90;
  var _isOn = true;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _width,
      child: Column(
        children: [
          SettingRow(
            label: 'Every',
            child: Stepper(
              label: 'Every',
              value: _bars,
              min: 1,
              max: 99,
              unit: 'bars',
              onChanged: (bars) => setState(() => _bars = bars),
            ),
          ),
          for (final isOn in [_isOn, !_isOn])
            SwitchRow(
              label: 'Always on top',
              explanation: 'Windows only',
              isOn: isOn,
              onChanged: (_) => setState(() => _isOn = !_isOn),
            ),
          ValueSlider(
            label: 'Volume',
            value: _volume,
            min: 0,
            max: 100,
            onChanged: (volume) => setState(() => _volume = volume),
          ),
          SizedBox(
            width: double.infinity,
            height: 68,
            child: TextButton(
              label: 'Start',
              color: AppColors.startButton,
              textColor: AppColors.white,
              fontSize: 24,
              onPressed: () {},
            ),
          ),
        ],
      ),
    );
  }
}
