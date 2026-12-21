import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/piece_editor.dart';
import '../data/playback_controls.dart';

/// The keys of the Qt app, and what they do.
enum KeyboardShortcut {
  startOrStop(
    'Space',
    'Start or stop',
    SingleActivator(LogicalKeyboardKey.space),
  ),
  sectionAbove(
    'Up',
    'Choose the section above',
    SingleActivator(LogicalKeyboardKey.arrowUp),
  ),
  sectionBelow(
    'Down',
    'Choose the section below',
    SingleActivator(LogicalKeyboardKey.arrowDown),
  ),
  moveSectionUp(
    'Ctrl+Up',
    'Move the section up',
    SingleActivator(LogicalKeyboardKey.arrowUp, control: true),
  ),
  moveSectionDown(
    'Ctrl+Down',
    'Move the section down',
    SingleActivator(LogicalKeyboardKey.arrowDown, control: true),
  );

  const KeyboardShortcut(this.keys, this.action, this.activator);

  /// As written on the keyboard.
  final String keys;
  final String action;
  final SingleActivator activator;

  bool get _isForSections => this != startOrStop;
}

/// Lets the keys work anywhere below it, as in the Qt app, except while typing. Space then starts
/// and stops even when a button has the focus, which Enter still presses.
class KeyboardShortcuts extends ConsumerWidget {
  const KeyboardShortcuts({
    required this.hasSections,
    required this.child,
    super.key,
  });

  /// Only where the sections can be seen. Elsewhere, the arrow keys keep their usual work.
  final bool hasSections;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Shortcuts(
      shortcuts: {
        for (final shortcut in KeyboardShortcut.values)
          if (hasSections || !shortcut._isForSections)
            shortcut.activator: _ShortcutIntent(shortcut),
      },
      child: Actions(
        actions: {_ShortcutIntent: _ShortcutAction(ref)},
        // Gives the keys somewhere to start from before anything else has the focus. As a scope, it
        // leaves the screens below free to take the focus when they open.
        child: FocusScope(autofocus: true, child: child),
      ),
    );
  }
}

class _ShortcutIntent extends Intent {
  const _ShortcutIntent(this.shortcut);

  final KeyboardShortcut shortcut;
}

class _ShortcutAction extends Action<_ShortcutIntent> {
  _ShortcutAction(this._ref);

  final WidgetRef _ref;

  /// A key that is not used here goes on to the one that has the focus.
  @override
  bool isEnabled(_ShortcutIntent intent) =>
      !_isTyping &&
      !(intent.shortcut._isForSections &&
          _ref.read(isSpeedTrainerRunningProvider));

  static bool get _isTyping {
    final focused = FocusManager.instance.primaryFocus?.context;
    return focused != null &&
        (focused.widget is EditableText ||
            focused.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  @override
  void invoke(_ShortcutIntent intent) {
    final piece = _ref.read(pieceProvider);
    final editor = _ref.read(pieceProvider.notifier);
    switch (intent.shortcut) {
      case KeyboardShortcut.startOrStop:
        _ref.read(playbackControlsProvider).startOrStop();
      case KeyboardShortcut.sectionAbove:
        if (!piece.isFirstSelected) editor.select(piece.selected - 1);
      case KeyboardShortcut.sectionBelow:
        if (!piece.isLastSelected) editor.select(piece.selected + 1);
      case KeyboardShortcut.moveSectionUp:
        if (!piece.isFirstSelected) editor.moveSection(-1);
      case KeyboardShortcut.moveSectionDown:
        if (!piece.isLastSelected) editor.moveSection(1);
    }
  }
}
