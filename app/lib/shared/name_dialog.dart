import 'package:flutter/widgets.dart';

import '../data/names.dart';
import 'controls/buttons.dart';
import 'controls/dialog.dart';
import 'controls/text_entry.dart';
import 'theme.dart';

/// Asks for a name, without spaces around it. Null after Cancel.
///
/// A name in [taken] is refused, and a free one offered instead. [thing] is what gets the name, such
/// as "piece".
Future<String?> askForName(
  BuildContext context, {
  required String title,
  required String action,
  required String thing,
  String name = '',
  Set<String> taken = const {},
}) => openDialog(
  context,
  (_) => _NameDialog(
    title: title,
    action: action,
    thing: thing,
    name: name,
    taken: taken,
  ),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.action,
    required this.thing,
    required this.name,
    required this.taken,
  });

  final String title;
  final String action;
  final String thing;
  final String name;
  final Set<String> taken;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  /// Selected, so that typing replaces it.
  late final _text = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.name,
      selection: TextSelection(baseOffset: 0, extentOffset: widget.name.length),
    ),
  );

  /// Offered once the user has asked for a name that is taken.
  String? _freeName;

  String get _name => _text.text.trim();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _finish() {
    if (_name.isEmpty) return;
    if (widget.taken.contains(_name)) {
      setState(() => _freeName = freeName(_name, widget.taken));
    } else {
      Navigator.of(context).pop(_name);
    }
  }

  void _useFreeName(String name) {
    _text.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
    setState(() => _freeName = null);
  }

  @override
  Widget build(BuildContext context) {
    final freeName = _freeName;
    return Dialog(
      title: widget.title,
      action: widget.action,
      onAction: _name.isEmpty ? null : _finish,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.light),
            ),
            child: TextEntry(
              controller: _text,
              label: 'Name',
              isFirst: true,
              onChanged: (_) => setState(() => _freeName = null),
              onEntered: _finish,
            ),
          ),
          if (freeName != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                'There is already a ${widget.thing} with this name.',
                style: AppText.quiet,
              ),
            ),
            Container(
              height: 38,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.outline),
              ),
              child: TextButton(
                label: 'Use “$freeName”',
                onPressed: () => _useFreeName(freeName),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
