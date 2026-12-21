import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../../shared/theme.dart';
import 'beat_info.dart';
import 'heard.dart';

/// The beat's number in a ring, which glows on every beat.
class PulseStyle extends StatelessWidget {
  const PulseStyle(this.section, {super.key});

  static const _size = 240.0;
  static const _ring = 14.0;
  static const _numberSize = 150.0;

  /// As in the Qt app.
  static const _glow = Duration(milliseconds: 260);

  /// How strong the ring stays between beats.
  static const _between = 0.5;

  final Section section;

  @override
  Widget build(BuildContext context) {
    final accent = Accent.of(context);
    return HeardBuilder(
      section: section,
      builder: (context, heard) => StyleLayout(
        section: section,
        bpm: heard.bpm,
        picture: BeatFlash(
          beatKey: heard.beatKey,
          duration: _glow,
          builder: (context, strength) => Container(
            width: _size,
            height: _size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: accent.withValues(
                  alpha: _between + (1 - _between) * strength,
                ),
                width: _ring,
              ),
            ),
            child: _BeatNumber(heard.beat + 1, size: _numberSize),
          ),
        ),
      ),
    );
  }
}

/// The beat's number as large as it fits. [StageFlash] goes behind the whole Beat Window.
class StageStyle extends StatelessWidget {
  const StageStyle(this.section, {super.key});

  static const _numberSize = 290.0;

  final Section section;

  @override
  Widget build(BuildContext context) {
    return HeardBuilder(
      section: section,
      builder: (context, heard) => StyleLayout(
        section: section,
        bpm: heard.bpm,
        picture: _BeatNumber(heard.beat + 1, size: _numberSize),
      ),
    );
  }
}

/// Behind the Stage style: a colour that flashes on every beat, and stays dark while stopped.
class StageFlash extends StatelessWidget {
  const StageFlash({required this.section, required this.child, super.key});

  /// As in the Qt app.
  static const _flash = Duration(milliseconds: 180);

  final Section section;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final stage = Accent.stageOf(context);
    return HeardBuilder(
      section: section,
      builder: (context, heard) => BeatFlash(
        beatKey: heard.beatKey,
        duration: _flash,
        builder: (context, strength) => ColoredBox(
          color: heard.isPlaying
              ? Color.lerp(AppColors.beatWindow, stage, strength)!
              : AppColors.beatWindow,
          child: child,
        ),
      ),
    );
  }
}

class _BeatNumber extends StatelessWidget {
  const _BeatNumber(this.number, {required this.size});

  static const _lineHeight = .86;

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withNoTextScaling(
      child: Text(
        '$number',
        semanticsLabel: 'Beat $number',
        style: TextStyle(
          fontSize: size,
          height: _lineHeight,
          fontWeight: FontWeight.w500,
          letterSpacing: size * -.02,
        ),
      ),
    );
  }
}
