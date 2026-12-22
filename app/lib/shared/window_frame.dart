import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme.dart';

/// How much room to keep free at the top in full screen, in place of the strip the system keeps
/// for the camera. Null keeps that strip free. Set on Android, where the app can fill the whole
/// screen and then only has to keep clear of its rounded corners.
final topClearanceProvider = Provider<double?>((ref) => null);

/// Whether there are status and navigation bars that full screen hides. Only on Android.
final hasSystemBarsProvider = Provider<bool>((ref) => false);

/// Whether the Beat Window can open in a window of its own. Not on Android, where it only opens
/// inside the app.
final hasOwnWindowsProvider = Provider<bool>((ref) => true);

/// How far rounded corners of this radius reach in, measured where they curve at 45°. Content
/// that keeps at least as far from the sides stays inside the curve.
double clearOfCorners(double radius) => radius * (1 - sqrt1_2);

/// What every window of the app has in common.
class WindowFrame extends StatelessWidget {
  const WindowFrame({
    required this.title,
    required this.child,
    this.background = AppColors.background,
    this.accent = AppColors.accent,
    this.topClearance,
    super.key,
  });

  final String title;
  final Color background;

  /// The one the user chose.
  final Color accent;

  /// See [topClearanceProvider].
  final double? topClearance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clearance = topClearance;
    return WidgetsApp(
      title: title,
      color: accent,
      debugShowCheckedModeBanner: false,
      textStyle: AppText.normal,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
      builder: (context, navigator) => Accent(
        colour: accent,
        child: ColoredBox(
          color: background,
          child: clearance == null
              ? SafeArea(child: navigator!)
              : Padding(
                  padding: EdgeInsets.only(top: clearance),
                  // Also for the lists, which would keep the strip free themselves.
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: SafeArea(top: false, child: navigator!),
                  ),
                ),
        ),
      ),
      // Lets the keyboard in without a click first.
      home: FocusScope(autofocus: true, child: child),
    );
  }
}
