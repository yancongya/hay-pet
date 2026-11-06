import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/remote_pet_deletion_recovery_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/settings/sync_backup_screen.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/remote_pet_deletion_recovery.dart';
import 'package:haypet_mobile/services/settings_field_protocol.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('deferred upload stays visible after pull and retry clears it',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'access_token': 'test-token',
      'sync_service_mode': 'cloud',
      'auto_sync': false,
    });
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var pulls = 0;
    var pushes = 0;
    final client = MockClient((request) async {
      Object data;
      if (request.url.path.endsWith('/auth/me')) {
        data = {'id': 'account'};
      } else if (request.url.path.endsWith('/settings')) {
        data = {
          'protocol_version': 2,
          'settings': settingsPatch(settingsDefaults),
          'field_versions': <String, dynamic>{}
        };
      } else if (request.url.path.endsWith('/sync/pull')) {
        pulls++;
        data = {'changes': [], 'cursor': 0, 'has_more': false};
      } else if (request.url.path.endsWith('/sync/push')) {
        pushes++;
        data = {
          'results': [
            {'entity_type': 'photo', 'entity_id': 'photo', 'status': 'accepted'}
          ]
        };
      } else {
        throw StateError('Unexpected ${request.url}');
      }
      return http.Response(jsonEncode(data), 200,
          headers: {'content-type': 'application/json'});
    });
    addTearDown(client.close);
    final container = ProviderContainer(overrides: [
      accountApiClientProvider.overrideWithValue(ApiClient(
          httpClient: client, tokenProvider: () async => 'test-token')),
      syncChangeStoreProvider.overrideWith(
          (ref) => _DeferredStore(ref.watch(accountStorageScopeProvider))),
      accountSettingsStoreProvider.overrideWith((ref) =>
          AccountSettingsStore(ref.watch(accountStorageScopeProvider))),
      remotePetDeletionRecoveryProvider
          .overrideWithValue(const RemotePetDeletionRecovery()),
      petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await container
        .read(sessionProvider.notifier)
        .setToken('test-token', verifiedUserId: 'account');
    final store = container.read(syncChangeStoreProvider) as _DeferredStore;
    await store.enqueue(PendingSyncChange(
        localId: 'photo:create',
        entityType: 'photo',
        entityId: 'photo',
        action: 'create',
        updatedAt: DateTime.utc(2026, 11, 6),
        data: const {'url': '/uploads/account/pet/photo.png'}));
    await container.read(syncBackupProvider.notifier).load();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SyncBackupScreen())));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('手动同步'));
    await tester.tap(find.text('手动同步'));
    await tester.pumpAndSettle();
    final state = container.read(syncBackupProvider);
    expect(state.pendingLocalChanges, 1);
    expect(state.lastPushDeferred, 1);
    expect(state.hasUnfinishedPush, isTrue);
    expect((pulls, pushes), (1, 0));
    expect(find.textContaining('同步尚未全部完成：1 条待同步，1 条媒体待上传'), findsOneWidget);
    expect(find.textContaining('同步完成：上传'), findsNothing);
    expect((await store.listPending()).single.retryCount, 1);
    expect(tester.takeException(), isNull);

    store.defer = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.text('手动同步'));
    await tester.pumpAndSettle();
    expect((pulls, pushes), (2, 1));
    expect(container.read(syncBackupProvider).hasUnfinishedPush, isFalse);
    expect(find.text('同步完成：上传 1 条，拉取 0 条'), findsOneWidget);
    expect(await store.listPending(), isEmpty);
    expect(tester.takeException(), isNull);
  });
}

class _DeferredStore extends SyncChangeStore {
  _DeferredStore(super.scope) : super.scoped();
  bool defer = true;

  @override
  Future<PendingSyncChange?> prepareForPush(
      PendingSyncChange change, ApiClient client,
      {bool Function()? isCurrentSession}) async {
    if (defer) {
      throw ApiException(statusCode: 503, message: 'upload unavailable');
    }
    return change;
  }
}
