import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file: text looks as in the app, instead of as blocks.
Future<void> testExecutable(FutureOr<void> Function() tests) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final font = FontLoader('Barlow Semi Condensed');
  for (final weight in ['Regular', 'Medium', 'SemiBold']) {
    final bytes = File('fonts/BarlowSemiCondensed-$weight.ttf').readAsBytes();
    font.addFont(bytes.then(ByteData.sublistView));
  }
  await font.load();
  await tests();
}
