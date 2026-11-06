import 'dart:async';

enum MediaUseKind { draft, playback, transfer, read }

typedef MediaUseFactory = Future<MediaUse> Function(MediaUseKind kind,
    {Iterable<String> sources});

/// Owns a media operation until its asynchronous work and native consumer end.
class MediaUse {
  MediaUse({
    Future<void> Function()? beforeRun,
    Future<void> Function()? release,
    Map<Object, Object> zoneValues = const {},
  })  : _beforeRun = beforeRun,
        _release = release,
        _zoneValues = Map.unmodifiable(zoneValues);

  final Future<void> Function()? _beforeRun;
  final Future<void> Function()? _release;
  final Map<Object, Object> _zoneValues;
  var _running = 0;
  var _closing = false;
  Completer<void>? _idle;
  Future<void>? _closed;

  Future<T> run<T>(Future<T> Function() action) async {
    if (_closing) throw StateError('媒体使用已结束，请重新打开');
    _running++;
    try {
      await _beforeRun?.call();
      return await runZoned(action, zoneValues: _zoneValues);
    } finally {
      if (--_running == 0) {
        _idle?.complete();
        _idle = null;
      }
    }
  }

  /// A failed release retains the persistent claim; it never expires by age.
  Future<void> close() {
    _closing = true;
    return _closed ??= _finish();
  }

  Future<void> _finish() async {
    if (_running > 0) await (_idle ??= Completer<void>()).future;
    try {
      await _release?.call();
    } catch (_) {
      // A closed/unreadable account database must retain protection, including
      // during logout. Never reopen or modify the next account to release it.
    }
  }
}
