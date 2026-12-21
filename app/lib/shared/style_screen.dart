import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/settings.dart';
import '../data/settings_editor.dart';
import 'controls/choice_row.dart';
import 'controls/sheet.dart';

/// The Beat Window's styles for sections without a polyrhythm, or with one. Choosing one goes
/// back.
class StyleScreen extends ConsumerWidget {
  const StyleScreen({
    required this.forPolyrhythm,
    required this.onClose,
    super.key,
  });

  final bool forPolyrhythm;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(
      settingsProvider.select(
        (s) => forPolyrhythm ? s.polyrhythmStyle : s.style,
      ),
    );
    return Sheet(
      title: forPolyrhythm ? 'Style with a polyrhythm' : 'Style',
      onClose: onClose,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final style in forPolyrhythm ? polyrhythmStyles : plainStyles)
              ChoiceRow(
                label: styleNames[style]!,
                isChosen: style == chosen,
                onPressed: () {
                  ref
                      .read(settingsProvider.notifier)
                      .changeStyle(style, forPolyrhythm: forPolyrhythm);
                  onClose();
                },
              ),
          ],
        ),
      ),
    );
  }
}
