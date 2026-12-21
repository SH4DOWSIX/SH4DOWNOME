import 'package:flutter/widgets.dart';

import 'theme.dart';

/// What every window of the app has in common.
class WindowFrame extends StatelessWidget {
  const WindowFrame({
    required this.title,
    required this.child,
    this.background = AppColors.background,
    super.key,
  });

  final String title;
  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: title,
      color: AppColors.accent,
      debugShowCheckedModeBanner: false,
      textStyle: AppText.normal,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
      builder: (context, navigator) => ColoredBox(
        color: background,
        child: SafeArea(child: navigator!),
      ),
      // Lets the keyboard in without a click first.
      home: FocusScope(autofocus: true, child: child),
    );
  }
}
