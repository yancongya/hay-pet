import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/native_backup_snapshot.dart';

final scope = AccountStorageScope.visitor(
    backendUrl: 'https://offline.example.test/api/v1');
final date = DateTime.utc(2026, 12, 27, 12);
Future<void> pet(AppDatabase db, String id, String name) =>
    db.into(db.petRows).insert(PetRowsCompanion.insert(
        id: id, name: name, createdAt: date, updatedAt: date));
Future<void> weight(AppDatabase db, String id, String petId) =>
    db.into(db.weightRows).insert(WeightRowsCompanion.insert(
        id: id,
        petId: petId,
        weight: 100,
        date: '2026-12-27',
        createdAt: date,
        updatedAt: date));

void main() {
  test(
      'all pets and records captured, stable IDs survive restore and repeat is idempotent',
      () async {
    final source = AppDatabase.memory(), dest = AppDatabase.memory();
    addTearDown(source.close);
    addTearDown(dest.close);
    await pet(source, 'pet-a', 'A');
    await pet(source, 'pet-b', 'B');
    await weight(source, 'wa', 'pet-a');
    await weight(source, 'wb', 'pet-b');
    final snapshot = await NativeBackupSnapshot.capture(source, scope,
        isCurrent: () => true);
    expect(snapshot.pets.length, 2);
    expect(snapshot.weights.length, 2);
    final portable = NativeBackupSnapshot.fromJson(
        jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>);
    final first =
        await portable.mergeStructured(dest, scope, isCurrent: () => true);
    expect(first.added, 4);
    expect(first.duplicates, 0);
    final second =
        await portable.mergeStructured(dest, scope, isCurrent: () => true);
    expect(second.added, 0);
    expect(second.duplicates, 4);
    expect((await dest.select(dest.weightRows).get()).map((v) => v.id),
        containsAll(['wa', 'wb']));
  });
  test('different content for existing ID rolls back every new row', () async {
    final source = AppDatabase.memory(), dest = AppDatabase.memory();
    addTearDown(source.close);
    addTearDown(dest.close);
    await pet(source, 'pet-a', 'new first');
    await pet(source, 'pet-b', 'remote B');
    await pet(dest, 'pet-b', 'local B');
    final snapshot = await NativeBackupSnapshot.capture(source, scope,
        isCurrent: () => true);
    await expectLater(
        snapshot.mergeStructured(dest, scope, isCurrent: () => true),
        throwsFormatException);
    final rows = await dest.select(dest.petRows).get();
    expect(rows.single.name, 'local B');
    expect(rows.single.id, 'pet-b');
  });
  test('wrong scope, stale session and device-only media fail closed',
      () async {
    final source = AppDatabase.memory(), dest = AppDatabase.memory();
    addTearDown(source.close);
    addTearDown(dest.close);
    await source.into(source.petRows).insert(PetRowsCompanion.insert(
        id: 'pet-a',
        name: 'A',
        avatarUrl: const Value('local-media://source/asset.png'),
        createdAt: date,
        updatedAt: date));
    final snapshot = await NativeBackupSnapshot.capture(source, scope,
        isCurrent: () => true);
    await expectLater(
        snapshot.mergeStructured(dest, scope, isCurrent: () => true),
        throwsFormatException);
    await expectLater(
        NativeBackupSnapshot.capture(source, scope, isCurrent: () => false),
        throwsStateError);
    await expectLater(
        NativeBackupSnapshot.capture(
            source,
            AccountStorageScope.account(
                backendUrl: 'https://cloud.example.test/api/v1',
                userId: 'other'),
            isCurrent: () => true),
        throwsStateError);
    expect(await dest.select(dest.petRows).get(), isEmpty);
  });
}
