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
