import 'package:flutter/widgets.dart';

import '../theme.dart';

/// A thin line with something the user should know, above the buttons at the bottom.
class MessageBar extends StatelessWidget {
  const MessageBar(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: const BoxDecoration(
          color: AppColors.selected,
          border: Border(top: BorderSide(color: AppColors.lines)),
        ),
        child: Text(
          message,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }
}
