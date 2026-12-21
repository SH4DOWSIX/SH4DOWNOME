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
      builder: (context, _) => ColoredBox(
        color: background,
        // Lets the keyboard in without a click first.
        child: FocusScope(autofocus: true, child: SafeArea(child: child)),
      ),
    );
  }
}
