import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'buttons.dart';

/// A thin line with something the user should know, above the buttons at the bottom. It may end
/// with buttons that act on it.
class MessageBar extends StatelessWidget {
  const MessageBar(this.message, {this.actions = const [], super.key});

  final String message;
  final List<({String label, VoidCallback onPressed})> actions;

  /// Big enough to press, and still a thin line.
  static const _actionHeight = 36.0;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      message,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 14),
    );
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.only(
          left: 16,
          right: actions.isEmpty ? 16 : 4,
          top: actions.isEmpty ? 6 : 0,
          bottom: actions.isEmpty ? 6 : 0,
        ),
        decoration: const BoxDecoration(
          color: AppColors.selected,
          border: Border(top: BorderSide(color: AppColors.lines)),
        ),
        child: actions.isEmpty
            ? text
            : Row(
                children: [
                  Expanded(child: text),
                  for (final action in actions)
                    SizedBox(
                      height: _actionHeight,
                      child: TextButton(
                        label: action.label,
                        fontSize: 14,
                        onPressed: action.onPressed,
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
