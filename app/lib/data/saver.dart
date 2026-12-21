import 'dart:async';

/// Saves a moment after the last of several changes, one save at a time.
class Saver {
  Saver(this._save);

  /// Dragging the tempo or a slider makes many changes in a row.
  static const _delay = Duration(milliseconds: 500);

  /// Saves what there is at that moment.
  final Future<void> Function() _save;
  Timer? _soon;

  /// The saving that is going on. The next one waits for it.
  Future<void> _last = Future.value();

  void saveSoon() {
    _soon?.cancel();
    _soon = Timer(_delay, () => unawaited(_saveNow()));
  }

  /// Returns when everything is saved.
  Future<void> finish() async {
    if (_soon?.isActive ?? false) {
      _soon?.cancel();
      await _saveNow();
    }
    await _last;
  }

  void cancel() => _soon?.cancel();

  Future<void> _saveNow() => _last = _last.then((_) => _save());
}
