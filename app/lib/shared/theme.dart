import 'package:flutter/widgets.dart';

/// The main style values of the approved designs, from `docs/design/README.md`.
abstract final class AppColors {
  static const background = Color(0xFF101214);
  static const beatWindow = Color(0xFF000000);
  static const light = Color(0xFFE9E7E1);
  static const accent = Color(0xFFD0252B);
  static const startButton = Color(0xFFC11E24);
  static const lines = Color(0xFF2B2F34);
  static const quietText = Color(0xFFA2A7AE);
}

abstract final class AppText {
  static const normal = TextStyle(
    color: AppColors.light,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    // Digits of equal width, so that a changing number does not move.
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
