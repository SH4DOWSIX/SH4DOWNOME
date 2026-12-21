import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/piece_editor.dart';
import '../../data/practice_settings.dart';
import '../../shared/controls/pressable.dart';
import '../../shared/dial/dial.dart';
import '../../shared/notation/notation.dart';
import '../../shared/tempo_dial.dart';
import '../../shared/theme.dart';

/// The dial, with the rhythm and the count-in in the corners around it.
class DialArea extends ConsumerWidget {
  const DialArea({required this.size, super.key});

  static const narrowHeight = 352.0;
  static const _narrowRoom = EdgeInsets.only(top: 8);
  static const _wideRoom = EdgeInsets.all(15);
  static const _narrowEdges = EdgeInsets.fromLTRB(16, 4, 16, 10);
  static const _wideEdges = EdgeInsets.fromLTRB(28, 24, 28, 20);

  final DialSize size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(pieceProvider.select((piece) => piece.section));
    final isWide = size == DialSize.wide;
    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: isWide ? _wideRoom : _narrowRoom,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: isWide ? Alignment.center : Alignment.topCenter,
            child: TempoDial(
              section: section,
              size: size,
              onTempoTyped: ref.read(pieceProvider.notifier).changeTempo,
            ),
          ),
        ),
        Padding(
          padding: isWide ? _wideEdges : _narrowEdges,
          child: const _Corners(),
        ),
      ],
    );
  }
}

class _Corners extends ConsumerWidget {
  const _Corners();

  static const _notationHeight = 26.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(pieceProvider.select((piece) => piece.section));
    final hasCountIn = ref.watch(
      practiceSettingsProvider.select((settings) => settings.hasCountIn),
    );
    final isLocked = ref.watch(isSpeedTrainerRunningProvider);
    final time = '${section.timeTop}/${section.timeBottom}';
    final polyrhythm = section.polyrhythm;
    final ratio = polyrhythm == null
        ? 'Off'
        : '${polyrhythm.main}:${polyrhythm.secondary}';
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _Corner(name: 'Time', value: time, child: Text(time)),
            _Corner(
              name: 'Subdivision',
              isRight: true,
              child: Notation(section.notes, height: _notationHeight),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _Corner(
              name: 'Polyrhythm',
              value: ratio,
              isOn: polyrhythm != null,
              onPressed: isLocked
                  ? null
                  : ref.read(pieceProvider.notifier).switchPolyrhythm,
              child: Text(ratio),
            ),
            _Corner(
              name: 'Count-in',
              isRight: true,
              isOn: hasCountIn,
              onPressed: ref
                  .read(practiceSettingsProvider.notifier)
                  .switchCountIn,
              child: _Lamp(isOn: hasCountIn),
            ),
          ],
        ),
      ],
    );
  }
}

/// A name with its value below it. Time and Subdivision open their screens from phase 5 on.
class _Corner extends StatelessWidget {
  const _Corner({
    required this.name,
    required this.child,
    this.value,
    this.isRight = false,
    this.isOn,
    this.onPressed,
  });

  static const _size = Size(80, 52);
  static const _valueHeight = 26.0;

  final String name;

  /// What a screen reader says after the name.
  final String? value;
  final Widget child;
  final bool isRight;
  final bool? isOn;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      label: value == null ? name : '$name: $value',
      isOn: isOn,
      onPressed: onPressed,
      child: SizedBox.fromSize(
        size: _size,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: isRight
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(name, style: AppText.quiet),
              ),
            ),
            SizedBox(
              height: _valueHeight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: DefaultTextStyle.merge(
                  style: AppText.strong.copyWith(fontSize: 20),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Filled while something is on.
class _Lamp extends StatelessWidget {
  const _Lamp({required this.isOn});

  final bool isOn;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 10,
      decoration: BoxDecoration(
        color: isOn ? AppColors.light : null,
        border: Border.all(color: AppColors.quietText),
      ),
    );
  }
}
