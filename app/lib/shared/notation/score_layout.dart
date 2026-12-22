import 'dart:math';

import '../../engine/engine.dart';
import 'engraving.dart';

/// Where each note of a pattern goes, in lines of music. Measured in pixels.
class ScoreLayout {
  /// [positions] says where each note starts in beats, and [length] how long the pattern is.
  /// [beams] says how many beats each beam of a bar takes in, as [beamsOf] does: one each if null.
  factory ScoreLayout(
    List<Note> notes, {
    required List<double> positions,
    required double length,
    required int beatsInBar,
    required double width,
    List<int>? beams,
    double firstIndent = _firstIndent,
  }) {
    final groups = beams ?? List.filled(beatsInBar, 1);
    final units = _unitsOf(notes, positions, length, beatsInBar, groups);
    final lines = _linesOf(units, width, firstIndent);
    final isWholeBars = length > _tolerance && _isWhole(length / beatsInBar);
    return ScoreLayout._([
      for (final (index, line) in lines.indexed)
        line.place(
          width: width,
          isFirst: index == 0,
          isLast: index == lines.length - 1,
          hasFinalBarline: isWholeBars,
        ),
    ]);
  }

  ScoreLayout._(this.lines);

  static const lineHeight = 112.0;
  static const betweenLines = 6.0;

  /// From the left of a note's place to the left of its head.
  static const headInset = 6.0;

  final List<ScoreLine> lines;
}

/// One line of music.
class ScoreLine {
  const ScoreLine({
    required this.notes,
    required this.groups,
    required this.barlines,
    required this.hasTimeSignature,
    required this.cursor,
  });

  final List<ScoreNote> notes;

  /// Runs of notes, by their place in the pattern, that share a beam or a tuplet number: each beat
  /// or group of beats, or each tuplet.
  final List<List<int>> groups;

  /// The left side of each barline.
  final List<double> barlines;
  final bool hasTimeSignature;

  /// Where the next note would go, on the last line only.
  final double? cursor;
}

/// A note at its place in a line.
class ScoreNote {
  const ScoreNote({
    required this.index,
    required this.note,
    required this.left,
    required this.width,
    required this.beat,
  });

  /// Its place in the pattern.
  final int index;
  final Note note;
  final double left;
  final double width;

  /// The number to count, from 1, if it starts a beat.
  final int? beat;
}

const _tolerance = 1e-6;

/// By note value, from whole to 64th, as in the design.
const _noteWidths = [66.0, 54.0, 44.0, 35.0, 29.0, 25.0, 22.0];
const _roomForDot = 9.0;

/// A note with a flag, and no beam, takes this much room at least, so that its flag stays clear
/// of the next note.
const _roomForFlag = 32.0;
const _roomForBarline = 14.0;

/// Room for the time signature.
const _firstIndent = 30.0;
const _indent = 4.0;
const _rightMargin = 8.0;
const _mostStretch = 1.7;
const _barlineInset = 2.0;
const _finalBarlineRoom = 9.0;
const _cursorInset = 4.0;
const _cursorRoom = 3.0;

bool _isWhole(double value) => (value - value.round()).abs() < _tolerance;

/// Notes that stay together on a line.
class _Unit {
  _Unit({required this.startsBar});

  final bool startsBar;

  /// Each with its place in the pattern, the beat it starts, if any, and its width.
  final notes = <(int, Note, int?, double)>[];

  double get width => notes.fold(0, (sum, note) => sum + note.$4);

  double get barRoom => startsBar ? _roomForBarline : 0;
}

/// How many beats of a bar each beam takes in, as music is usually written: one beat each, but
/// with a beat of an eighth or shorter in simple time, beams of two beats and the last of three
/// if there is one left, such as 2 + 2 + 3 in 7/8. A bar of three beats or fewer is one beam, as in
/// 3/8.
List<int> beamsOf(int timeTop, int timeBottom, int beatsInBar) {
  final isCompound = beatsInBar != timeTop;
  if (isCompound || timeBottom <= 4) return List.filled(beatsInBar, 1);
  if (beatsInBar <= 3) return [beatsInBar];
  return [
    for (var beat = 0; beat < beatsInBar ~/ 2 - 1; beat++) 2,
    beatsInBar.isOdd ? 3 : 2,
  ];
}

/// Which beam of the bar, counted on through the bars, the beat at [position] is under.
int _beamAt(double position, int beatsInBar, List<int> beams) {
  final beat = (position + _tolerance).floor();
  var inBar = beat % beatsInBar;
  var beam = 0;
  while (beam < beams.length - 1 && inBar >= beams[beam]) {
    inBar -= beams[beam];
    beam++;
  }
  return beat ~/ beatsInBar * beams.length + beam;
}

List<_Unit> _unitsOf(
  List<Note> notes,
  List<double> positions,
  double length,
  int beatsInBar,
  List<int> beams,
) {
  final units = <_Unit>[];
  Object? previousKey;
  // A tuplet ends when it lasts a whole number of times its number of its first note.
  int? tuplet;
  var tupletFull = 0.0;
  var tupletSum = 0.0;
  var tuplets = 0;
  for (final (index, note) in notes.indexed) {
    final position = positions[index];
    final end = index + 1 < notes.length ? positions[index + 1] : length;
    final Object key;
    if (note.tuplet case final number?) {
      if (number != tuplet) {
        tuplet = number;
        tupletFull = number * (end - position);
        tupletSum = 0;
        tuplets++;
      }
      key = ('tuplet', tuplets);
      tupletSum += end - position;
      if (_isWhole(tupletSum / tupletFull)) tuplet = null;
    } else {
      tuplet = null;
      key = ('beam', _beamAt(position, beatsInBar, beams));
    }
    if (key != previousKey) {
      final startsBar =
          position > _tolerance && _isWhole(position / beatsInBar);
      units.add(_Unit(startsBar: startsBar));
      previousKey = key;
    }
    final beat = _isWhole(position) ? position.round() % beatsInBar + 1 : null;
    units.last.notes.add((index, note, beat, _widthOf(note)));
  }
  for (final unit in units) {
    _makeRoomForFlags(unit.notes);
  }
  return units;
}

double _widthOf(Note note) =>
    _noteWidths[note.value.index] + (note.isDotted ? _roomForDot : 0);

/// A note shares a beam with a note next to it in its unit, if both have flags.
void _makeRoomForFlags(List<(int, Note, int?, double)> notes) {
  bool hasFlag(int place) =>
      place >= 0 &&
      place < notes.length &&
      notes[place].$2.stroke != Stroke.rest &&
      flagsOf(notes[place].$2.value) > 0;
  for (var place = 0; place < notes.length; place++) {
    final isAlone =
        hasFlag(place) && !hasFlag(place - 1) && !hasFlag(place + 1);
    final (index, note, beat, width) = notes[place];
    if (isAlone) notes[place] = (index, note, beat, max(width, _roomForFlag));
  }
}

class _Line {
  _Line(this.indent);

  final double indent;
  final units = <_Unit>[];
  var width = 0.0;

  /// Whether the next line starts a bar, so that this one ends with a barline.
  var endsBar = false;

  ScoreLine place({
    required double width,
    required bool isFirst,
    required bool isLast,
    required bool hasFinalBarline,
  }) {
    final room = width - _rightMargin - indent;
    final stretch = this.width == 0
        ? 1.0
        : min(isLast ? 1.0 : _mostStretch, room / this.width);
    final notes = <ScoreNote>[];
    final groups = <List<int>>[];
    final barlines = <double>[];
    var x = indent;
    for (final (place, unit) in units.indexed) {
      if (unit.startsBar && place > 0) {
        barlines.add(x + _barlineInset);
        x += unit.barRoom * stretch;
      }
      groups.add([for (final (index, _, _, _) in unit.notes) index]);
      for (final (index, note, beat, width) in unit.notes) {
        final noteWidth = width * stretch;
        notes.add(
          ScoreNote(
            index: index,
            note: note,
            left: x,
            width: noteWidth,
            beat: beat,
          ),
        );
        x += noteWidth;
      }
    }
    if (endsBar) barlines.add(min(x + _barlineInset, width - _cursorRoom));
    double? cursor;
    if (isLast) {
      if (hasFinalBarline) {
        barlines.add(x + _barlineInset);
        x += _finalBarlineRoom;
      }
      cursor = min(x + _cursorInset, width - _cursorRoom);
    }
    return ScoreLine(
      notes: notes,
      groups: groups,
      barlines: barlines,
      hasTimeSignature: isFirst,
      cursor: cursor,
    );
  }
}

List<_Line> _linesOf(List<_Unit> units, double width, double firstIndent) {
  final lines = [_Line(firstIndent)];
  for (final unit in units) {
    var line = lines.last;
    final isFull =
        line.units.isNotEmpty &&
        line.indent + line.width + unit.width + unit.barRoom >
            width - _rightMargin;
    if (isFull) {
      line.endsBar = unit.startsBar;
      lines.add(line = _Line(_indent));
    }
    line.units.add(unit);
    line.width += unit.width + (line.units.length > 1 ? unit.barRoom : 0);
  }
  return lines;
}
