import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haypet_mobile/services/backup_secret_store.dart';

void main() {
  test('changing the origin binding cannot reuse a different source credential',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const store = BackupSecretStore();
    await store.write(prefs, 'backup.webdav.password', 'secret',
        binding: 'old-origin');
    expect(
        await store.read(prefs, 'backup.webdav.password',
            binding: 'new-origin'),
        '');
    expect(
        await store.read(prefs, 'backup.webdav.password',
            binding: 'old-origin'),
        'secret');
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('legacy credentials migrate only after verified secure storage',
      () async {
    SharedPreferences.setMockInitialValues(
        {'backup.webdav.password': 'qa-secret'});
    final prefs = await SharedPreferences.getInstance();
    const store = BackupSecretStore();
    expect(await store.read(prefs, 'backup.webdav.password'), 'qa-secret');
    expect(prefs.containsKey('backup.webdav.password'), false);
    expect(prefs.getBool('secure.backup.backup.webdav.password'), true);
    expect(
        jsonDecode((await const FlutterSecureStorage()
            .read(key: 'backup.webdav.password'))!)['value'],
        'qa-secret');
    expect(await store.read(prefs, 'backup.webdav.password'), 'qa-secret');
  });
  test('separate source credentials stay separate and out of prefs', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const store = BackupSecretStore();
    await store.write(prefs, 'backup.webdav.password', 'dav');
    await store.write(prefs, 'backup.s3.secret_key', 's3');
    expect(await store.read(prefs, 'backup.webdav.password'), 'dav');
    expect(await store.read(prefs, 'backup.s3.secret_key'), 's3');
    expect(prefs.getKeys(), everyElement(startsWith('secure.backup.')));
  });
}
