import 'package:flutter/widgets.dart';

/// Shows what it holds, but lets nothing in it be pressed or reached with the keyboard.
class Locked extends StatelessWidget {
  const Locked({required this.isLocked, required this.child, super.key});

  final bool isLocked;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    excluding: isLocked,
    child: IgnorePointer(ignoring: isLocked, child: child),
  );
}
