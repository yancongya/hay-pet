import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _types = ['pet', 'user_tag', 'photo'];

Map<String, dynamic> _data(String type, {String name = 'Local'}) => {
      'id': 'entity-1',
      'name': name,
      'type': type == 'pet' ? 'parrot' : 'image',
      'pet_id': 'entity-1',
      'url': '/uploads/test.png',
      'scope': 'photo',
      'normalized_name': name.toLowerCase(),
      'user_id': 'account-a',
      'created_at': '2026-11-05T00:00:00Z',
      'updated_at': '2026-11-05T00:00:00Z',
    };

Map<String, dynamic> _change(String type, String action,
        {Map<String, dynamic>? data}) =>
    {
      'entity_type': type,
      'entity_id': 'entity-1',
      'action': action,
      if (action != 'delete' || data != null) 'data': data ?? _data(type),
    };

void main() {
  late AppDatabase db;
  late SyncChangeStore queue;
  late SyncPullApplier applier;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase.memory();
    queue = SyncChangeStore.scoped(AccountStorageScope.account(
        backendUrl: 'https://pull.example/api/v1', userId: 'account-a'));
    applier = SyncPullApplier(database: db, changeStore: queue);
  });
  tearDown(() => db.close());

  Future<String?> name(String type) async {
    final table = switch (type) {
      'pet' => 'pet_rows',
      'user_tag' => 'user_tag_rows',
      _ => 'photo_rows',
    };
    final rows = await db.customSelect('SELECT name FROM $table').get();
    return rows.isEmpty ? null : rows.single.read<String>('name');
  }

  for (final type in _types) {
    for (final localAction in ['create', 'update', 'delete']) {
      for (final remoteAction in ['update', 'delete']) {
        test('$type pending $localAction defers remote $remoteAction',
            () async {
          if (localAction != 'delete') {
            await applier.applyChanges([_change(type, 'create')]);
          }
          final pending = PendingSyncChange(
              localId: 'queued-$type',
              entityType: type,
              entityId: 'entity-1',
              action: localAction,
              data: localAction == 'delete' ? null : _data(type),
              updatedAt: DateTime.utc(2026, 11, 5));
          await queue.enqueue(pending);
          final remote = _change(type, remoteAction,
              data: remoteAction == 'delete'
                  ? null
                  : _data(type, name: 'Remote'));
          final summary = await applier.applyChanges([remote]);
          expect((summary.applied, summary.skipped), (0, 1));
          expect(await name(type), localAction == 'delete' ? null : 'Local');
          expect((await queue.listPending()).single.toJson(), pending.toJson());
          await queue.clear();
          final retry = await applier.applyChanges([remote]);
          expect((retry.applied, retry.skipped), (1, 0));
          if (remoteAction == 'update') expect(await name(type), 'Remote');
        });
      }
    }

    for (final action in ['create', 'update', 'delete']) {
      test('$type rejects mismatched envelope IDs for $action', () async {
        final summary = await applier.applyChanges([
          _change(type, action, data: {..._data(type), 'id': 'foreign-id'}),
        ]);
        expect((summary.applied, summary.skipped), (0, 1));
        expect(await name(type), isNull);
      });
    }
    test('$type rejects unsupported actions without writing', () async {
      final summary = await applier.applyChanges([_change(type, 'rename')]);
      expect((summary.applied, summary.skipped), (0, 1));
      expect(await name(type), isNull);
    });
  }

  for (final type in ['weight', 'expense', 'event', 'photo']) {
    test('pet deletion defers pending $type owner, other pets can apply',
        () async {
      await applier.applyChanges([_change('pet', 'create')]);
      await queue.enqueue(PendingSyncChange(
          localId: 'pending-child',
          entityType: type,
          entityId: 'child',
          action: 'create',
          data: const {'pet_id': 'entity-1'},
          updatedAt: DateTime.utc(2026, 11, 5)));
      final result = await applier.applyChanges([
        _change('pet', 'delete'),
        {..._change('pet', 'delete'), 'entity_id': 'other-pet'},
      ]);
      expect((result.applied, result.skipped), (1, 1));
      expect(await name('pet'), 'Local');
      await queue.clear();
      expect(
          (await applier.applyChanges([_change('pet', 'delete')])).applied, 1);
      expect(await name('pet'), isNull);
    });
  }
}
