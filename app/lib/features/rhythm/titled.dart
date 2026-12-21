import 'package:flutter/widgets.dart';

import '../../shared/theme.dart';

/// A part of a sheet with its name above it.
class Titled extends StatelessWidget {
  const Titled({
    required this.title,
    required this.child,
    this.hint,
    super.key,
  });

  final String title;

  /// Another way to do the same.
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: AppText.strong),
              ),
            ),
            if (hint case final hint?) Text(hint, style: AppText.quiet),
          ],
        ),
        child,
      ],
    );
  }
}
