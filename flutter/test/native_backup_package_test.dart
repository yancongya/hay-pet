import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/native_backup_package.dart';
import 'package:haypet_mobile/services/native_media_store.dart';

final sourceScope = AccountStorageScope.visitor(
    backendUrl: 'https://source.example.test/api/v1');
final destScope =
    AccountStorageScope.visitor(backendUrl: 'https://dest.example.test/api/v1');
final at = DateTime.utc(2026, 12, 28);
final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Y9Zp9sAAAAASUVORK5CYII=');

Future<void> addPet(AppDatabase db, String id, String name) async {
  await db.into(db.petRows).insert(PetRowsCompanion.insert(
      id: id, name: name, createdAt: at, updatedAt: at));
}

void main() {
  test(
      'real native media bytes, all pets, namespace rewrite, repeated restore and tamper denial',
      () async {
    final source = AppDatabase.memory(), dest = AppDatabase.memory();
    addTearDown(source.close);
    addTearDown(dest.close);
    final a = await Directory.systemTemp.createTemp('heypet-backup-a-');
    final b = await Directory.systemTemp.createTemp('heypet-backup-b-');
    addTearDown(() => a.delete(recursive: true));
    addTearDown(() => b.delete(recursive: true));
    final sourceStore =
        NativeMediaStore(source, scope: sourceScope, directory: a);
    final destStore = NativeMediaStore(dest, scope: destScope, directory: b);
    await addPet(source, 'pet-a', 'A');
    await addPet(source, 'pet-b', 'B');
    final upload =
        await sourceStore.stage('pet-a', filename: 'avatar.png', bytes: png);
    final original = upload['url'] as String;
    await (source.update(source.petRows)
          ..where((row) => row.id.equals('pet-a')))
        .write(PetRowsCompanion(avatarUrl: Value(original)));
    final pkg = await PortableNativeBackup.capture(
        source, sourceScope, sourceStore,
        isCurrent: () => true);
    expect(pkg.attachmentCount, 1);
    final parsed = PortableNativeBackup.parse(pkg.bytes);
    final result =
        await parsed.restore(dest, destScope, destStore, isCurrent: () => true);
    expect(result.added, 2);
    final avatar = (await (dest.select(dest.petRows)
              ..where((row) => row.id.equals('pet-a')))
            .getSingle())
        .avatarUrl!;
    expect(avatar, startsWith('local-media://${destScope.namespace}/'));
    expect(avatar, isNot(original));
    expect(await destStore.readLocalBytes(avatar), png);
    final second =
        await parsed.restore(dest, destScope, destStore, isCurrent: () => true);
    expect(second.duplicates, 2);
    expect((await dest.select(dest.nativeMediaRows).get()).length, 1);
    final doc = jsonDecode(utf8.decode(pkg.bytes)) as Map<String, dynamic>;
    (doc['media'] as List).first['sha256'] = List.filled(64, '0').join();
    expect(
        () => PortableNativeBackup.parse(
            Uint8List.fromList(utf8.encode(jsonEncode(doc)))),
        throwsFormatException);
  });
  test('conflicting local row rolls back and new staged attachment is cleaned',
      () async {
    final source = AppDatabase.memory(), dest = AppDatabase.memory();
    addTearDown(source.close);
    addTearDown(dest.close);
    final a = await Directory.systemTemp.createTemp('heypet-backup-ca-');
    final b = await Directory.systemTemp.createTemp('heypet-backup-cb-');
    addTearDown(() => a.delete(recursive: true));
    addTearDown(() => b.delete(recursive: true));
    final sourceStore =
        NativeMediaStore(source, scope: sourceScope, directory: a);
    final destStore = NativeMediaStore(dest, scope: destScope, directory: b);
    await addPet(source, 'pet-a', 'A');
    await addPet(dest, 'pet-a', 'local conflict');
    final upload =
        await sourceStore.stage('pet-a', filename: 'avatar.png', bytes: png);
    await source
        .update(source.petRows)
        .write(PetRowsCompanion(avatarUrl: Value(upload['url'] as String)));
    final pkg = await PortableNativeBackup.capture(
        source, sourceScope, sourceStore,
        isCurrent: () => true);
    final parsed = PortableNativeBackup.parse(pkg.bytes);
    await expectLater(
        parsed.restore(dest, destScope, destStore, isCurrent: () => true),
        throwsFormatException);
    expect(
        (await dest.select(dest.petRows).get()).single.name, 'local conflict');
    expect(await dest.select(dest.nativeMediaRows).get(), isEmpty);
    final files =
        await b.list(recursive: true).where((entry) => entry is File).toList();
    expect(files, isEmpty);
  });
}
