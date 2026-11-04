import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Test the plugin persistence boundary without adding a production dependency.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _queueKey = 'sync.pending_changes.v1';
const _countKey = 'sync.pending_count';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('already stale enqueue does not attempt any preference write', () async {
    final initial = _initialValues();
    final backend = _install(initial);
    await expectLater(
        const SyncChangeStore()
            .enqueue(_change('same', 2), isCurrentSession: () => false),
        throwsStateError);
    expect(backend.writes, isEmpty);
    await _expectRestored(backend, initial);
  });

  test('session is checked after waiting for an earlier store operation',
      () async {
    final backend = _install({});
    final started = Completer<void>();
    final release = Completer<void>();
    var blocked = false;
    backend.onWrite = (key, value) async {
      if (key == 'flutter.$_queueKey' && !blocked) {
        blocked = true;
        started.complete();
        await release.future;
      }
      return true;
    };
    final first = const SyncChangeStore().enqueue(_change('first', 1));
    await started.future;
    var active = true;
    final stale = const SyncChangeStore()
        .enqueue(_change('stale', 1), isCurrentSession: () => active);
    final failed = expectLater(stale, throwsStateError);
    active = false;
    release.complete();
    await first;
    await failed;

    expect(backend.writes, ['flutter.$_queueKey', 'flutter.$_countKey']);
    expect(
        (await const SyncChangeStore().listPending()).single.entityId, 'first');
  });

  for (final key in [_queueKey, _countKey]) {
    test('stale acknowledgement during $key rolls back both persisted keys',
        () async {
      final initial = _initialValues();
      final backend = _install(initial);
      var active = true;
      backend.onWrite = (writtenKey, value) async {
        if (writtenKey == 'flutter.$key') active = false;
        return true;
      };
      await expectLater(
        const SyncChangeStore().reconcilePush(
          submitted: [_change('same', 1)],
          acknowledgedLocalIds: {_change('same', 1).localId},
          isCurrentSession: () => active,
        ),
        throwsStateError,
      );
      await _expectRestored(backend, initial);
    });

    for (final populated in [true, false]) {
      test('session invalidation during $key restores populated=$populated',
          () async {
        final initial = populated ? _initialValues() : <String, Object>{};
        final backend = _install(initial);
        final started = Completer<void>();
        final release = Completer<void>();
        var blocked = false;
        var active = true;
        backend.onWrite = (writtenKey, value) async {
          if (writtenKey == 'flutter.$key' && !blocked) {
            blocked = true;
            started.complete();
            await release.future;
          }
          return true;
        };
        final pending = const SyncChangeStore()
            .enqueue(_change('same', 2), isCurrentSession: () => active);
        final failed = expectLater(pending, throwsStateError);
        await started.future;
        active = false;
        release.complete();
        await failed;

        await _expectRestored(backend, initial);
        final restored = await const SyncChangeStore().listPending();
        expect(restored.map((item) => item.toJson()),
            populated ? [_change('same', 1).toJson()] : isEmpty);
      });
    }

    for (final failure in ['false', 'throw']) {
      test('$key returning $failure restores a failed queue clear', () async {
        final initial = _initialValues();
        final backend = _install(initial);
        var failedWrite = false;
        backend.onWrite = (writtenKey, value) async {
          if (writtenKey == 'flutter.$key' && !failedWrite) {
            failedWrite = true;
            if (failure == 'throw') throw StateError('Platform clear failed');
            return false;
          }
          return true;
        };
        await expectLater(const SyncChangeStore().clear(), throwsStateError);
        await _expectRestored(backend, initial);
      });

      test('$key returning $failure rolls back and rejects enqueue', () async {
        final initial = _initialValues();
        final backend = _install(initial);
        var failedWrite = false;
        backend.onWrite = (writtenKey, value) async {
          if (writtenKey == 'flutter.$key' && !failedWrite) {
            failedWrite = true;
            if (failure == 'throw') throw StateError('Platform write failed');
            return false;
          }
          return true;
        };
        await expectLater(const SyncChangeStore().enqueue(_change('same', 2)),
            throwsStateError);
        await _expectRestored(backend, initial);
        await const SyncChangeStore().enqueue(_change('next', 1));
        expect(
            (await const SyncChangeStore().listPending())
                .map((r) => r.entityId),
            ['same', 'next']);
      });
    }
  }

  test('rollback finishes before the next enqueue observes or writes the queue',
      () async {
    final initial = _initialValues();
    final backend = _install(initial);
    final prefs = await SharedPreferences.getInstance();
    final writeStarted = Completer<void>();
    final releaseWrite = Completer<void>();
    final restoreStarted = Completer<void>();
    final releaseRestore = Completer<void>();
    var firstWrite = true;
    var active = true;
    backend.onWrite = (key, value) async {
      if (key == 'flutter.$_queueKey' && firstWrite) {
        firstWrite = false;
        writeStarted.complete();
        await releaseWrite.future;
      } else if (key == 'flutter.$_countKey' && value == initial[_countKey]) {
        restoreStarted.complete();
        await releaseRestore.future;
      }
      return true;
    };
    final pending = const SyncChangeStore()
        .enqueue(_change('same', 2), isCurrentSession: () => active);
    final failed = expectLater(pending, throwsStateError);
    await writeStarted.future;
    active = false;
    releaseWrite.complete();
    // Do not await a rollback signal: the pre-fix implementation never emits it.
    await Future<void>.delayed(Duration.zero);
    final didStartRestore = restoreStarted.isCompleted;
    bool? observedRestored;
    var followerCompleted = false;
    final follower = const SyncChangeStore().enqueue(_change('next', 1),
        isCurrentSession: () {
      observedRestored ??= prefs.getString(_queueKey) == initial[_queueKey] &&
          prefs.getInt(_countKey) == initial[_countKey];
      return true;
    }).then((_) => followerCompleted = true);
    await Future<void>.delayed(Duration.zero);
    final overtookRestore = followerCompleted;
    releaseRestore.complete();
    await failed;
    await follower;

    expect(didStartRestore, isTrue);
    expect(overtookRestore, isFalse);
    expect(observedRestored, isTrue);
    expect((await const SyncChangeStore().listPending()).map((r) => r.toJson()),
        [_change('same', 1).toJson(), _change('next', 1).toJson()]);
  });

  test('rollback reports a failed restore and still attempts both keys',
      () async {
    final initial = _initialValues();
    final backend = _install(initial);
    var active = true;
    backend.onWrite = (key, value) async {
      if (key == 'flutter.$_queueKey') {
        if (active) {
          active = false;
          return true;
        }
        return false;
      }
      return true;
    };
    await expectLater(
        const SyncChangeStore()
            .enqueue(_change('same', 2), isCurrentSession: () => active),
        throwsA(isA<StateError>().having(
            (error) => error.message, 'message', contains('rollback'))));
    expect(backend.writes,
        ['flutter.$_queueKey', 'flutter.$_queueKey', 'flutter.$_countKey']);
  });
}

Map<String, Object> _initialValues() => {
      _queueKey: const JsonEncoder.withIndent('  ').convert([
        {..._change('same', 1).toJson(), 'unknown_field': 'retain raw content'},
      ]),
      _countKey: 37,
      'unrelated': 'keep',
    };

_ControlledPreferences _install(Map<String, Object> initial) {
  final backend = _ControlledPreferences({
    for (final entry in initial.entries) 'flutter.${entry.key}': entry.value,
  });
  SharedPreferencesStorePlatform.instance = backend;
  return backend;
}

Future<void> _expectRestored(
    _ControlledPreferences backend, Map<String, Object> initial) async {
  final prefs = await SharedPreferences.getInstance();
  expect(prefs.getString(_queueKey), initial[_queueKey]);
  expect(prefs.getInt(_countKey), initial[_countKey]);
  expect(await backend.getAll(), {
    for (final entry in initial.entries) 'flutter.${entry.key}': entry.value,
  });
}

PendingSyncChange _change(String id, int version) => PendingSyncChange(
      localId: '$id:$version',
      entityType: 'event',
      entityId: id,
      action: 'update',
      data: {'notes': 'version $version'},
      updatedAt: DateTime.utc(2026, 11, 3, 0, 0, version),
      retryCount: version,
      lastError: 'retry $version',
    );

class _ControlledPreferences extends InMemorySharedPreferencesStore {
  _ControlledPreferences(super.data) : super.withData();

  final writes = <String>[];
  Future<bool> Function(String key, Object? value)? onWrite;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    writes.add(key);
    await super.setValue(valueType, key, value);
    return await onWrite?.call(key, value) ?? true;
  }

  @override
  Future<bool> remove(String key) async {
    writes.add(key);
    await super.remove(key);
    return await onWrite?.call(key, null) ?? true;
  }
}
