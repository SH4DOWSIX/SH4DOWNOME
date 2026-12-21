import 'dart:math';

import 'package:flutter/widgets.dart';

/// Scrolls no further than it takes to see the whole row, in a list with rows of one height.
void revealRow(ScrollController scroll, int index, double rowHeight) {
  if (!scroll.hasClients) return;
  final position = scroll.position;
  final top = index * rowHeight;
  final bottom = top + rowHeight - position.viewportDimension;
  if (bottom > top) return;
  final nearest = position.pixels.clamp(bottom, top);
  // The list may have become shorter.
  scroll.jumpTo(min(nearest, position.maxScrollExtent));
}
