import 'package:flutter/widgets.dart';

/// The colours of the approved designs, from `docs/design/`.
abstract final class AppColors {
  static const background = Color(0xFF101214);
  static const beatWindow = Color(0xFF000000);
  static const light = Color(0xFFE9E7E1);

  /// What is selected or sounding right now.
  static const white = Color(0xFFFFFFFF);
  static const accent = Color(0xFFD0252B);
  static const startButton = Color(0xFFC11E24);
  static const lines = Color(0xFF2B2F34);
  static const quietText = Color(0xFFA2A7AE);
  static const selected = Color(0xFF1E2124);
  static const outline = Color(0xFF4B5057);

  /// Barlines, and the outline of buttons beside a light one.
  static const strongOutline = Color(0xFF767C84);

  /// Between the choices of a grid.
  static const grid = Color(0xFF3A3F45);

  /// Over the screen that a dialog opens above.
  static const behindDialog = Color(0xB3000000);

  /// The accent colours that Settings offers, by name. Any other can be made there too.
  static const accentChoices = {
    'Red': accent,
    'Orange': Color(0xFFC2570C),
    'Green': Color(0xFF2F8F4E),
    'Blue': Color(0xFF2F6FDB),
    'Violet': Color(0xFF8250DF),
  };
}

/// The accent colour the user chose, for what is selected or sounding right now.
class Accent extends InheritedWidget {
  const Accent({required this.colour, required super.child, super.key});

  /// The note that is heard in the pattern editor, a shade lighter than the accent.
  static const _designedHeard = Color(0xFFFF4A50);

  /// The Stage style of the Beat Window, a shade darker than the Start button.
  static const _designedStage = Color(0xFFB81D22);

  final Color colour;

  /// [AppColors.accent] where no other was chosen.
  static Color of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Accent>()?.colour ??
      AppColors.accent;

  /// For the Start button: a shade darker, as [AppColors.startButton] is of the designs' red.
  static Color startOf(BuildContext context) =>
      _shade(of(context), AppColors.startButton);

  /// For what is heard right now: a shade lighter.
  static Color heardOf(BuildContext context) =>
      _shade(of(context), _designedHeard);

  /// For the Stage style of the Beat Window: a shade darker than [startOf].
  static Color stageOf(BuildContext context) =>
      _shade(of(context), _designedStage);

  /// Is to [accent] as [designed] is to the designs' red.
  static Color _shade(Color accent, Color designed) {
    if (accent == AppColors.accent) return designed;
    final red = HSVColor.fromColor(AppColors.accent);
    final shade = HSVColor.fromColor(designed);
    final chosen = HSVColor.fromColor(accent);
    return HSVColor.fromAHSV(
      1,
      (chosen.hue + shade.hue - red.hue) % 360,
      (chosen.saturation * shade.saturation / red.saturation).clamp(0, 1),
      (chosen.value * shade.value / red.value).clamp(0, 1),
    ).toColor();
  }

  @override
  bool updateShouldNotify(Accent old) => old.colour != colour;
}

abstract final class AppText {
  static const normal = TextStyle(
    color: AppColors.light,
    fontFamily: 'Barlow Semi Condensed',
    fontSize: 16,
    fontWeight: FontWeight.w400,
    // Digits of equal width, so that a changing number does not move.
    fontFeatures: [FontFeature.tabularFigures()],
    // Centred in its line, as in the designs.
    leadingDistribution: TextLeadingDistribution.even,
  );

  static const strong = TextStyle(fontWeight: FontWeight.w600);
  static const quiet = TextStyle(fontSize: 14, color: AppColors.quietText);
}
