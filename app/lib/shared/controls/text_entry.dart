import 'package:flutter/widgets.dart';

import '../theme.dart';

/// One line of text to type in. It has no frame of its own.
class TextEntry extends StatefulWidget {
  const TextEntry({
    required this.controller,
    required this.label,
    this.hint,
    this.isFirst = false,
    this.fontSize = 18,
    this.onChanged,
    this.onEntered,
    super.key,
  });

  final TextEditingController controller;

  /// What to type, for a screen reader.
  final String label;

  /// Shown while there is no text.
  final String? hint;

  /// Whether it can be typed in straight away, without pressing it first.
  final bool isFirst;
  final double fontSize;
  final ValueChanged<String>? onChanged;

  /// After Enter.
  final VoidCallback? onEntered;

  @override
  State<TextEntry> createState() => _TextEntryState();
}

class _TextEntryState extends State<TextEntry>
    implements TextSelectionGestureDetectorBuilderDelegate {
  final _focus = FocusNode();

  /// Lets the mouse place the cursor and select text.
  late final _gestures = TextSelectionGestureDetectorBuilder(delegate: this);

  @override
  final editableTextKey = GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style
        .copyWith(fontSize: widget.fontSize);
    final hint = widget.hint;
    return Semantics(
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.text,
        child: _gestures.buildGestureDetector(
          behavior: HitTestBehavior.opaque,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              if (hint != null)
                ValueListenableBuilder(
                  valueListenable: widget.controller,
                  builder: (_, typed, _) => typed.text.isEmpty
                      ? ExcludeSemantics(
                          child: Text(
                            hint,
                            maxLines: 1,
                            style: style.copyWith(color: AppColors.quietText),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              EditableText(
                key: editableTextKey,
                controller: widget.controller,
                focusNode: _focus,
                autofocus: widget.isFirst,
                style: style,
                cursorColor: Accent.of(context),
                backgroundCursorColor: AppColors.lines,
                selectionColor: AppColors.outline,
                rendererIgnoresPointer: true,
                onChanged: widget.onChanged,
                // Without this, Enter would also leave the text.
                onEditingComplete: widget.onEntered ?? () {},
              ),
            ],
          ),
        ),
      ),
    );
  }
}
