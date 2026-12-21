import 'package:flutter/widgets.dart';

import '../../data/settings.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/check_row.dart';
import '../../shared/controls/message_bar.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/theme.dart';

/// Pieces to choose, each with a check box, and a button below that does something with them.
class ChoosePieces extends StatelessWidget {
  const ChoosePieces({
    required this.title,
    required this.wording,
    required this.verb,
    required this.names,
    required this.chosen,
    required this.onChanged,
    required this.onClose,
    required this.onAction,
    this.notes = const {},
    this.locked = const {},
    this.emptyText,
    this.message,
    super.key,
  });

  final String title;
  final Wording wording;

  /// What the button does, before how many: Export, Import.
  final String verb;

  /// In the order they are shown.
  final List<String> names;
  final Set<String> chosen;

  /// Those that cannot be chosen.
  final Set<String> locked;
  final ValueChanged<Set<String>> onChanged;
  final VoidCallback onClose;
  final VoidCallback onAction;

  /// Quietly beside some of the names.
  final Map<String, String> notes;

  /// Instead of the list, while it is empty.
  final String? emptyText;

  /// Above the button, such as what went wrong.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    final count = chosen.length;
    return Sheet(
      title: title,
      onClose: onClose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CountLine(
            count: count,
            onAll: () => onChanged(names.toSet().difference(locked)),
            onNone: () => onChanged(const {}),
          ),
          Expanded(child: _list(context)),
          ?message == null ? null : MessageBar(message),
          SizedBox(
            height: 60,
            child: Disabled(
              isDisabled: count == 0,
              child: TextButton(
                label:
                    '$verb $count ${count == 1 ? wording.oneInText : wording.manyInText}',
                fontSize: 20,
                color: Accent.startOf(context),
                textColor: AppColors.white,
                onPressed: count == 0 ? null : onAction,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context) {
    final emptyText = this.emptyText;
    if (names.isEmpty && emptyText != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(emptyText, style: AppText.quiet),
      );
    }
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: ListView.builder(
        itemCount: names.length,
        itemExtent: CheckRow.height,
        itemBuilder: (_, row) {
          final name = names[row];
          return CheckRow(
            label: name,
            note: notes[name],
            isChecked: chosen.contains(name),
            onChanged: locked.contains(name)
                ? null
                : (isChecked) => onChanged(
                    isChecked ? {...chosen, name} : chosen.difference({name}),
                  ),
          );
        },
      ),
    );
  }
}

/// How many are chosen, and All and None.
class _CountLine extends StatelessWidget {
  const _CountLine({
    required this.count,
    required this.onAll,
    required this.onNone,
  });

  final int count;
  final VoidCallback onAll;
  final VoidCallback onNone;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 53,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$count selected',
              style: const TextStyle(fontSize: 16, color: AppColors.quietText),
            ),
          ),
          SizedBox(
            height: 44,
            child: TextButton(
              label: 'All',
              meaning: 'Select all',
              onPressed: onAll,
            ),
          ),
          SizedBox(
            height: 44,
            child: TextButton(
              label: 'None',
              meaning: 'Select none',
              onPressed: onNone,
            ),
          ),
        ],
      ),
    );
  }
}
