import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/native_backup_snapshot.dart';
import 'package:haypet_mobile/utils/insights_metrics.dart';

const custom =
    PetCustomField(id: 'field-1', title: 'Title', content: 'Content');
const draft = PetDraft(
    name: 'QA',
    acquisitionPrice: 125.5,
    contractDate: '2026-07-01',
    profileFieldOrder: ['name', 'acquisitionPrice', 'custom:field-1'],
    hiddenProfileFields: ['bandNumber'],
    customProfileFields: [custom]);
void main() {
  test(
      'Drift v18 migration preserves old rows, update preserves omitted fields, clearing explicit',
      () async {
    final dir = await Directory.systemTemp.createTemp('pet19-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/fixture.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    final old =
        await DriftPetRepository(db).createPet(const PetDraft(name: 'Old'));
    for (final key in [
      'acquisition_price',
      'profile_field_order_json',
      'hidden_profile_fields_json',
      'custom_profile_fields_json'
    ]) {
      await db.customStatement('ALTER TABLE pet_rows DROP COLUMN $key');
    }
    await db.customStatement('PRAGMA user_version=18');
    await db.close();
    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final repo = DriftPetRepository(db);
    final prior = (await repo.getPet(old.id))!;
    expect(prior.acquisitionPrice, isNull);
    expect(prior.profileFieldOrder, isEmpty);
    final pet = await repo.createPet(draft);
    final preserved =
        await repo.updatePet(pet.id, const PetDraft(name: 'Updated'));
    expect(preserved.acquisitionPrice, 125.5);
    expect(preserved.customProfileFields.single.id, 'field-1');
    expect(preserved.profileFieldOrder, draft.profileFieldOrder);
    final cleared = await repo.updatePet(
        pet.id, const PetDraft(name: 'Updated', clearAcquisitionPrice: true));
    expect(cleared.acquisitionPrice, isNull);
  });
  test('backup round trip and old portable snapshot defaults', () async {
    final db = AppDatabase.memory(), dest = AppDatabase.memory();
    addTearDown(db.close);
    addTearDown(dest.close);
    final scope = AccountStorageScope.visitor(
        backendUrl: 'https://offline.example.test/api/v1');
    final pet = await DriftPetRepository(db).createPet(draft);
    final doc =
        (await NativeBackupSnapshot.capture(db, scope, isCurrent: () => true))
            .toJson();
    final snapshot = NativeBackupSnapshot.fromJson(
        jsonDecode(jsonEncode(doc)) as Map<String, dynamic>);
    await snapshot.mergeStructured(dest, scope, isCurrent: () => true);
    final restored = (await DriftPetRepository(dest).getPet(pet.id))!;
    expect(restored.acquisitionPrice, 125.5);
    expect(restored.hiddenProfileFields, ['bandNumber']);
    expect(restored.customProfileFields.single.content, 'Content');
    final old = (doc['pets'] as List).single as Map;
    for (final key in [
      'acquisitionPrice',
      'profileFieldOrderJson',
      'hiddenProfileFieldsJson',
      'customProfileFieldsJson'
    ]) {
      old.remove(key);
    }
    final legacy = NativeBackupSnapshot.fromJson(doc);
    expect(legacy.pets.single.acquisitionPrice, isNull);
    expect(legacy.pets.single.profileFieldOrderJson, '[]');
  });
  test('lifetime and matching period include price once with true record count',
      () {
    final now = DateTime(2026, 7, 1);
    Pet pet(String? date, double? price) => Pet(
        id: 'p',
        name: 'QA',
        type: 'parrot',
        contractDate: date,
        acquisitionPrice: price,
        createdAt: now,
        updatedAt: now);
    final record = ExpenseRecord(
        id: 'e',
        petId: 'p',
        amount: 10,
        category: 'food',
        date: '2026-07-02',
        createdAt: now,
        updatedAt: now);
    InsightMetrics metrics(Pet p, InsightScope scope, int month) =>
        buildInsightMetrics(
            weightState: const WeightState(),
            expenseState: ExpenseState(records: [record]),
            eventState: const EventState(),
            scope: scope,
            focusDate: DateTime(2026, month, 1),
            pet: p);
    final july = metrics(pet('2026-07-01', 125.5), InsightScope.month, 7);
    expect(july.expense.total, 135.5);
    expect(july.expense.records.length, 1);
    expect(july.expense.transactionAverage, 10);
    expect(july.expense.trend.fold<double>(0, (s, v) => s + v.value), 135.5);
    expect(
        metrics(pet('2026-07-01', 125.5), InsightScope.month, 8).expense.total,
        0);
    expect(metrics(pet(null, 125.5), InsightScope.all, 7).expense.total, 135.5);
    expect(metrics(pet(null, 125.5), InsightScope.month, 7).expense.total, 10);
    expect(
        metrics(pet('2026-02-30', 125.5), InsightScope.year, 7).expense.total,
        10);
    expect(
        metrics(pet('2026-07-01', 0), InsightScope.month, 7).expense.total, 10);
  });
  test(
      'api draft preserves omitted keys and explicit null, rejects invalid input',
      () {
    expect(
        const PetDraft(name: 'QA').toApiJson().containsKey('acquisition_price'),
        false);
    expect(
        const PetDraft(name: 'QA', clearAcquisitionPrice: true)
            .toApiJson()['acquisition_price'],
        isNull);
    expect(() => const PetDraft(name: 'QA', acquisitionPrice: -1).toApiJson(),
        throwsArgumentError);
    expect(
        () => const PetDraft(name: 'QA', customProfileFields: [custom, custom])
            .toApiJson(),
        throwsArgumentError);
    expect(draft.toApiJson()['custom_profile_fields'], [custom.toJson()]);
  });
}
