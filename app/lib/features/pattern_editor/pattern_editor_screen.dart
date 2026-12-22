import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pattern_draft.dart';
import '../../data/pattern_editor.dart';
import '../../data/piece.dart';
import '../../data/piece_editor.dart';
import '../../data/playback_controls.dart';
import '../../engine/engine.dart';
import '../../shared/controls/app_icon.dart';
import '../../shared/controls/buttons.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/controls/sheet.dart';
import '../../shared/name_dialog.dart';
import '../../shared/playhead.dart';
import '../../shared/playhead_builder.dart';
import '../../shared/theme.dart';
import 'note_panel.dart';
import 'note_name.dart';
import 'score.dart';

/// Writes a custom pattern as sheet music. The chosen section plays it as it is written.
class PatternEditorScreen extends ConsumerStatefulWidget {
  const PatternEditorScreen({
    required this.index,
    required this.onClose,
    super.key,
  });

  /// The place of the saved pattern to change, or null for a new one.
  final int? index;
  final VoidCallback onClose;

  @override
  ConsumerState<PatternEditorScreen> createState() =>
      _PatternEditorScreenState();
}

class _PatternEditorScreenState extends ConsumerState<PatternEditorScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    ref.listenManual(patternEditorProvider(widget.index), _showAdded);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Notes added at the end come into view.
  void _showAdded(PatternDraft? before, PatternDraft after) {
    if (before == null ||
        after.selected != null ||
        after.notes.length <= before.notes.length) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _rename(PatternEditor editor, String name) async {
    final newName = await askForName(
      context,
      title: 'Rename pattern',
      action: 'Rename',
      thing: 'pattern',
      name: name,
      taken: editor.takenNames,
    );
    if (newName != null && mounted) editor.rename(newName);
  }

  @override
  Widget build(BuildContext context) {
    final provider = patternEditorProvider(widget.index);
    final draft = ref.watch(provider);
    final editor = ref.read(provider.notifier);
    final engine = ref.read(engineProvider);
    final section = ref.watch(pieceProvider.select((piece) => piece.section));
    final written = section
        .copyWith(notes: draft.notes, isCustom: true)
        .withPolyrhythm(null);
    final bar = draft.notes.isEmpty ? null : engine.barOf(written);
    final isPlaying = ref.watch(
      statusProvider.select((status) => status.value?.isPlaying ?? false),
    );
    return Sheet(
      title: widget.index == null ? 'New pattern' : 'Edit pattern',
      onClose: () {
        editor.cancel();
        widget.onClose();
      },
      doneLabel: 'Save',
      canBeDone: draft.notes.isNotEmpty,
      onDone: () {
        editor.save();
        widget.onClose();
      },
      // In a low window, as on a phone on its side, everything scrolls, and the score keeps one line.
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _NameRow(
                  draft: draft,
                  length: bar?.length ?? 0,
                  onRename: () => unawaited(_rename(editor, draft.name)),
                  onUndo: editor.undo,
                  onClear: editor.clear,
                ),
                Expanded(
                  child: _AtLeast(
                    Score.smallestHeight,
                    child: PlayheadBuilder(
                      builder: (context, playhead) => Score(
                        notes: draft.notes,
                        bar: bar,
                        timeTop: section.timeTop,
                        timeBottom: section.timeBottom,
                        beatsInBar: engine.beatsInBar(
                          section.timeTop,
                          section.timeBottom,
                        ),
                        selected: draft.selected,
                        heard: _heardNote(playhead, draft.notes),
                        showsCursor: draft.selected == null && !isPlaying,
                        onSelect: editor.select,
                        onDeselect: editor.deselect,
                        controller: _scroll,
                      ),
                    ),
                  ),
                ),
                NotePanel(
                  draft: draft,
                  editor: editor,
                  canWrite: (note) => engine.canWrite(
                    note,
                    section.timeTop,
                    section.timeBottom,
                  ),
                ),
                _PlayButton(
                  isPlaying: isPlaying,
                  canPlay: draft.notes.isNotEmpty,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Only while the pattern heard is the one written.
  static int? _heardNote(Playhead? playhead, List<Note> notes) {
    if (playhead == null) return null;
    final section = playhead.section;
    final isWritten =
        section.isCustom &&
        section.polyrhythm == null &&
        listEquals(section.notes, notes);
    return isWritten ? playhead.note : null;
  }
}

class _NameRow extends StatelessWidget {
  const _NameRow({
    required this.draft,
    required this.length,
    required this.onRename,
    required this.onUndo,
    required this.onClear,
  });

  final PatternDraft draft;

  /// In beats.
  final double length;
  final VoidCallback onRename;
  final VoidCallback onUndo;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final hasNotes = draft.notes.isNotEmpty;
    return Container(
      height: 49,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lines)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              label: 'Pattern name: ${draft.name}',
              onPressed: onRename,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  draft.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 8),
            child: Text.rich(
              lengthText(length),
              style: const TextStyle(color: AppColors.quietText),
            ),
          ),
          Disabled(
            isDisabled: !draft.canUndo,
            child: IconButton(
              icon: AppIcons.undo,
              label: 'Undo',
              iconSize: 20,
              onPressed: draft.canUndo ? onUndo : null,
            ),
          ),
          Disabled(
            isDisabled: !hasNotes,
            child: TextButton(
              label: 'Clear',
              fontWeight: FontWeight.w400,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              onPressed: hasNotes ? onClear : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// The same as Start: it plays the pattern over and over.
class _PlayButton extends ConsumerWidget {
  const _PlayButton({required this.isPlaying, required this.canPlay});

  final bool isPlaying;
  final bool canPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPressable = canPlay || isPlaying;
    return SizedBox(
      height: 56,
      child: TextButton(
        label: isPlaying ? 'Stop' : 'Play pattern',
        fontSize: 20,
        color: isPlaying ? AppColors.light : Accent.startOf(context),
        // Only the word is pale, as in the design.
        textColor: isPlaying
            ? AppColors.background
            : AppColors.white.withValues(alpha: isPressable ? 1 : _paleText),
        onPressed: isPressable
            ? ref.read(playbackControlsProvider).startOrStop
            : null,
      ),
    );
  }

  static const _paleText = 0.4;
}

/// Takes the room it is given, and at least [height]. Tells the scrolling around it that it needs
/// [height], which the score cannot tell, because it lays out its lines to fit the room.
class _AtLeast extends SingleChildRenderObjectWidget {
  const _AtLeast(this.height, {required super.child});

  final double height;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAtLeast(height);

  @override
  void updateRenderObject(BuildContext context, _RenderAtLeast renderObject) =>
      renderObject.additionalConstraints = BoxConstraints(minHeight: height);
}

class _RenderAtLeast extends RenderConstrainedBox {
  _RenderAtLeast(double height)
    : super(additionalConstraints: BoxConstraints(minHeight: height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      additionalConstraints.minHeight;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      additionalConstraints.minHeight;
}
