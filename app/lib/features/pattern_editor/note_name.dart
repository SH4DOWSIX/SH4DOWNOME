import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';

/// What a note is called, such as "dotted eighth note" or "16th rest, 5 to a beat".
String nameOf(Note note) {
  final value = switch (note.value) {
    NoteValue.whole => 'whole',
    NoteValue.half => 'half',
    NoteValue.quarter => 'quarter',
    NoteValue.eighth => 'eighth',
    NoteValue.sixteenth => '16th',
    NoteValue.thirtySecond => '32nd',
    NoteValue.sixtyFourth => '64th',
  };
  final kind = note.stroke == Stroke.rest ? 'rest' : 'note';
  final tuplet = switch (note.tuplet) {
    null => '',
    3 => ', triplet',
    final number => ', $number to a beat',
  };
  return '${note.isDotted ? 'dotted ' : ''}$value $kind$tuplet';
}

/// With its accent, if it has one.
String fullNameOf(Note note) =>
    note.stroke == Stroke.accent ? '${nameOf(note)}, accented' : nameOf(note);

const _fractions = [
  (1 / 2, '1/2'),
  (1 / 4, '1/4'),
  (3 / 4, '3/4'),
  (1 / 3, '1/3'),
  (2 / 3, '2/3'),
];

const _tolerance = 1e-4;

/// How long the pattern is, such as "2 beats" or "1¾ beats". The font has no ⅓ or ⅔, so all
/// fractions are made by the font's fraction feature, to look alike.
TextSpan lengthText(double beats) {
  final whole = (beats + _tolerance).floor();
  final part = beats - whole;
  final unit = beats > 1 + _tolerance || beats < _tolerance ? 'beats' : 'beat';
  if (part < _tolerance) return TextSpan(text: '$whole $unit');
  final fraction = _fractions
      .where((fraction) => (fraction.$1 - part).abs() < _tolerance)
      .firstOrNull;
  if (fraction == null) {
    return TextSpan(text: '${beats.toStringAsFixed(2)} $unit');
  }
  return TextSpan(
    children: [
      if (whole > 0) TextSpan(text: '$whole'),
      TextSpan(
        text: fraction.$2,
        style: const TextStyle(fontFeatures: [FontFeature.fractions()]),
      ),
      TextSpan(text: ' $unit'),
    ],
  );
}
