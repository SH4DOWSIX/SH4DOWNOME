import 'package:flutter/widgets.dart';

import '../../shared/theme.dart';

/// A part of a sheet with its name above it.
class Titled extends StatelessWidget {
  const Titled({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Semantics(header: true, child: Text(title, style: AppText.strong)),
        child,
      ],
    );
  }
}
