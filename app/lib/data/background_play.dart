import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'piece_editor.dart';

/// Keeps playback going while the app is out of sight. On Android, that takes a notification that
/// names what plays, with a Stop button. Windows plays on without anything.
abstract interface class BackgroundPlay {
  /// Playing, or now playing this instead.
  void play({required String piece, required String section});

  /// Nothing plays any more.
  void end();
}

/// Tests put another in its place.
final backgroundPlayProvider = Provider<BackgroundPlay>(
  (ref) =>
      Platform.isAndroid ? AndroidBackgroundPlay() : const NoBackgroundPlay(),
);

/// What plays, as the notification names it. Null while stopped.
final playingNamesProvider = Provider<({String piece, String section})?>((ref) {
  final isPlaying = ref.watch(
    statusProvider.select((status) => status.value?.isPlaying ?? false),
  );
  if (!isPlaying) return null;
  return ref.watch(
    pieceProvider.select(
      (piece) => (piece: piece.name, section: piece.section.label),
    ),
  );
});

class NoBackgroundPlay implements BackgroundPlay {
  const NoBackgroundPlay();

  @override
  void play({required String piece, required String section}) {}

  @override
  void end() {}
}

/// Runs the app's playback service, in `PlaybackService.kt`.
class AndroidBackgroundPlay implements BackgroundPlay {
  static const _channel = MethodChannel('sh4downome/background');

  @override
  void play({required String piece, required String section}) =>
      _send('play', {'piece': piece, 'section': section});

  @override
  void end() => _send('end');

  void _send(String method, [Map<String, String>? names]) => unawaited(
    _channel.invokeMethod<void>(method, names).catchError((Object _) {
      // Android would not start the service. Playback goes on while the app can be seen.
    }, test: (error) => error is PlatformException),
  );
}
