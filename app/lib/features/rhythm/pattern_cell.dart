import 'package:flutter/widgets.dart';

import '../../engine/engine.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/notation/notation.dart';
import '../../shared/theme.dart';

/// A rhythm as sheet music, with its name.
class PatternCell extends StatelessWidget {
  const PatternCell({
    required this.name,
    required this.notes,
    required this.isInUse,
    required this.onPressed,
    super.key,
  });

  static const height = 76.0;
  static const _notationHeight = 30.0;

  /// With a number over the notes, as in the designs.
  static const _tupletHeight = 32.0;

  final String name;
  final List<Note> notes;
  final bool isInUse;

  /// Null if it cannot be used here.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final hasNumber = notes.any((note) => note.tuplet != null);
    final cell = Pressable(
      label: name,
      isOn: isInUse,
      onPressed: onPressed,
      child: ColoredBox(
        color: isInUse ? AppColors.light : AppColors.background,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: isInUse ? AppColors.background : null),
          child: _NameBelow(
            name: name,
            gap: 6,
            child: Notation(
              notes,
              height: hasNumber ? _tupletHeight : _notationHeight,
            ),
          ),
        ),
      ),
    );
    return Disabled(isDisabled: onPressed == null, child: cell);
  }
}

/// Opens the pattern editor.
class NewPatternCell extends StatelessWidget {
  const NewPatternCell({required this.onPressed, super.key});

  static const _name = 'New pattern';

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Pressable(
    label: _name,
    onPressed: onPressed,
    child: const _NameBelow(name: _name, gap: 4, child: AppIcon(AppIcons.plus)),
  );
}

class _NameBelow extends StatelessWidget {
  const _NameBelow({
    required this.name,
    required this.gap,
    required this.child,
  });

  final String name;
  final double gap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: gap,
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: child),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(name, style: const TextStyle(fontSize: 14)),
        ),
      ],
    ),
  );
}
