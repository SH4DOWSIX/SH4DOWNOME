import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../../shared/theme.dart';
import 'beat_info.dart';
import 'heard.dart';

/// A bar for every note, filling up in the accent colour as the bar is played.
class SweepStyle extends StatelessWidget {
  const SweepStyle(this.section, {super.key});

  static const _height = 134.0;
  static const _titleSize = 27.0;

  final Section section;

  @override
  Widget build(BuildContext context) {
    return HeardBuilder(
      section: section,
      builder: (context, heard) => StyleLayout(
        section: section,
        bpm: heard.bpm,
        picture: Column(
          spacing: StyleLayout.gap,
          children: [
            Text(
              'Beat ${heard.beat + 1} / ${heard.marks.beats}',
              style: AppText.strong.copyWith(fontSize: _titleSize, height: 1),
            ),
            SizedBox(
              height: _height,
              width: double.infinity,
              child: CustomPaint(
                painter: _SweepPainter(heard, accent: Accent.of(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SweepPainter extends CustomPainter {
  _SweepPainter(this.heard, {required this.accent});

  static const _gap = 3.0;

  /// Between two beats, as well as [_gap].
  static const _beatGap = 5.0;

  /// Past this many notes, the gaps get narrower.
  static const _crowded = 32;
  static const _crowdedGap = 1.0;
  static const _restHeight = .4;

  final Heard heard;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final notes = heard.bar.notes;
    final isCrowded = notes.length > _crowded;
    final gap = isCrowded ? _crowdedGap : _gap;
    final beatGap = isCrowded ? _crowdedGap : _beatGap;
    final beatStarts = [
      for (final (index, note) in notes.indexed)
        if (index > 0 && heard.marks.isOnBeat(note)) index,
    ];
    final width =
        (size.width - gap * (notes.length - 1) - beatGap * beatStarts.length) /
        notes.length;
    final heardNote = heard.note;
    var x = 0.0;
    for (final (index, note) in notes.indexed) {
      if (beatStarts.contains(index)) x += beatGap;
      final height = note.stroke == Stroke.rest
          ? size.height * _restHeight
          : size.height;
      final color = switch (heardNote) {
        final heard? when index == heard => AppColors.white,
        final heard? when index < heard => accent,
        _ => AppColors.lines,
      };
      canvas.drawRect(
        Rect.fromLTWH(x, size.height - height, width, height),
        Paint()..color = color,
      );
      x += width + gap;
    }
  }

  @override
  bool shouldRepaint(_SweepPainter old) =>
      !identical(old.heard.bar, heard.bar) ||
      old.heard.note != heard.note ||
      old.accent != accent;
}

/// Like a metronome with a small green screen: the tempo, the beat, and a bar for every beat.
class LcdStyle extends StatelessWidget {
  const LcdStyle(this.section, {super.key});

  static const _screen = Color(0xFFA9B79C);
  static const _ink = Color(0xFF1A211B);
  static const _faintInk = Color(0xFF6B7863);
  static const _padding = 24.0;
  static const _height = 340.0;
  static const _tempoSize = 134.0;
  static const _beatSize = 26.0;
  static const _barsHeight = 84.0;
  static const _barsGap = 7.0;
  static const _restingBar = .36;

  final Section section;

  @override
  Widget build(BuildContext context) {
    return HeardBuilder(
      section: section,
      builder: (context, heard) => StyleLayout(
        section: section,
        picture: Container(
          height: _height,
          color: _screen,
          padding: const EdgeInsets.all(_padding),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: _ink),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    MediaQuery.withNoTextScaling(
                      child: Text(
                        '${heard.bpm}',
                        semanticsLabel: '${heard.bpm} beats per minute',
                        style: const TextStyle(
                          fontSize: _tempoSize,
                          height: .86,
                          fontWeight: FontWeight.w500,
                          letterSpacing: _tempoSize * -.02,
                        ),
                      ),
                    ),
                    Text(
                      'Beat ${heard.beat + 1} / ${heard.marks.beats}',
                      style: AppText.strong.copyWith(fontSize: _beatSize),
                    ),
                  ],
                ),
                SizedBox(
                  height: _barsHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: _barsGap,
                    children: [
                      for (var beat = 0; beat < heard.marks.beats; beat++)
                        Expanded(
                          child: FractionallySizedBox(
                            heightFactor: beat == heard.beat ? 1 : _restingBar,
                            child: ColoredBox(
                              color: beat == heard.beat ? _ink : _faintInk,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
