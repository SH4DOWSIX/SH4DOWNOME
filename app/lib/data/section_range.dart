import '../engine/engine.dart';

/// Sections at evenly stepped tempos, counted from the chosen section, which plays [from].
class SectionRange {
  const SectionRange({
    required this.from,
    required this.to,
    required this.step,
  });

  /// Seven sections, five BPM apart, as in the design. Down instead, where up has no room.
  factory SectionRange.startingAt(int from) {
    final up = from + _firstCount * _firstStep;
    return SectionRange(
      from: from,
      to: up <= Engine.fastestTempo
          ? up
          : (from - _firstCount * _firstStep).clamp(
              Engine.slowestTempo,
              Engine.fastestTempo,
            ),
      step: _firstStep,
    );
  }

  static const _firstCount = 7;
  static const _firstStep = 5;

  /// The widest step there can be, in BPM.
  static const largestStep = Engine.fastestTempo - Engine.slowestTempo;

  /// The tempo of the chosen section, in BPM.
  final int from;

  /// The tempo of the last new section, in BPM, or as near to it as the steps allow.
  final int to;

  /// In BPM. Always more than nothing.
  final int step;

  bool get isFalling => to < from;

  /// The tempos of the new sections, in the order they are played. [from] is not one of them.
  ///
  /// From 43 up to 80 in steps of 5 gives 48, 53 … 78.
  List<int> get newTempos {
    final count = (to - from).abs() ~/ step;
    final direction = isFalling ? -1 : 1;
    return [
      for (var place = 1; place <= count; place++)
        from + direction * place * step,
    ];
  }

  SectionRange copyWith({int? from, int? to, int? step}) => SectionRange(
    from: from ?? this.from,
    to: to ?? this.to,
    step: step ?? this.step,
  );
}
