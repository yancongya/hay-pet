import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/api_event_repository.dart';
import 'package:haypet_mobile/repositories/api_expense_repository.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_expense_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_event_repository.dart';
import 'package:haypet_mobile/repositories/syncing_expense_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/media_access_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final type in ['weight', 'expense', 'event']) {
    test('$type editing an existing record queues new local media before REST',
        () async {
      SharedPreferences.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp('haypet-media-edit-');
      final scope = AccountStorageScope.account(
          backendUrl: 'http://media-edit.test/api/v1', userId: 'account');
      final database = AppDatabase.open(scope: scope, directory: root);
      final client = MockClient((_) async =>
          throw StateError('Device-only media must not reach direct REST'));
      addTearDown(() async {
        client.close();
        await database.close();
        await root.delete(recursive: true);
      });
      final api = ApiClient(
          baseUrl: scope.backendUrl,
          httpClient: client,
          tokenProvider: () async => 'test-token');
      await database.into(database.petRows).insert(PetRowsCompanion.insert(
          id: 'pet',
          name: 'Pet',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now()));
      final media = NativeMediaStore(database, scope: scope, directory: root);
      final input = await media.stage('pet',
          filename: 'image.png', bytes: base64Decode(mediaTestPixel));
      final source = input['url'] as String;
      final store = DriftSyncChangeStore(database, scope: scope, media: media);
      const date = '2026-11-06T10:00:00Z';
      late String id;
      switch (type) {
        case 'weight':
          final local = DriftWeightRepository(database);
          id = (await local.createWeight(
                  'pet', const WeightDraft(weight: 40, unit: 'g', date: date)))
              .id;
          final saved = await SyncingWeightRepository(
                  local: local,
                  remote: ApiWeightRepository(api),
                  hasRemoteSession: () async => true,
                  changeStore: store)
              .updateWeight(
                  'pet',
                  id,
                  WeightDraft(
                      weight: 42, unit: 'g', date: date, images: [source]));
          expect(saved.images, [source]);
          expect(saved.weight, 42);
        case 'expense':
          final local = DriftExpenseRepository(database);
          id = (await local.createExpense('pet',
                  const ExpenseDraft(amount: 10, category: 'food', date: date)))
              .id;
          final saved = await SyncingExpenseRepository(
                  local: local,
                  remote: ApiExpenseRepository(api),
                  hasRemoteSession: () async => true,
                  changeStore: store)
              .updateExpense(
                  'pet',
                  id,
                  ExpenseDraft(
                      amount: 20,
                      category: 'food',
                      date: date,
                      images: [source]));
          expect(saved.images, [source]);
          expect(saved.amount, 20);
        case 'event':
          final local = DriftEventRepository(database);
          id = (await local.createEvent(
                  'pet',
                  const EventDraft(
                      recordType: 'general',
                      description: 'Before',
                      date: date)))
              .id;
          final saved = await SyncingEventRepository(
                  local: local,
                  remote: ApiEventRepository(api),
                  hasRemoteSession: () async => true,
                  changeStore: store)
              .updateEvent(
                  'pet',
                  id,
                  EventDraft(
                      recordType: 'general',
                      description: 'After',
                      date: date,
                      images: [source]));
          expect(saved.images, [source]);
          expect(saved.description, 'After');
      }
      final pending = (await store.listPending()).single;
      expect((pending.entityType, pending.entityId, pending.action),
          (type, id, 'update'));
      expect(pending.data!['images'], [source]);
      expect(await media.readLocalBytes(source), base64Decode(mediaTestPixel));
    });
  }
}
