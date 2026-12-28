import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Credentials are device-only. Legacy preferences are removed only after
/// a successful secure write and read-back, never on a failed migration.
class BackupSecretStore {
  const BackupSecretStore(
      {FlutterSecureStorage storage = const FlutterSecureStorage()})
      : _storage = storage;
  final FlutterSecureStorage _storage;
  String _marker(String key) => 'secure.backup.$key';
  Future<String> read(SharedPreferences prefs, String key,
      {String binding = ''}) async {
    final legacy = prefs.getString(key);
    if (prefs.getBool(_marker(key)) == true) {
      final value = await _storage.read(key: key);
      if (value == null) return '';
      final record = jsonDecode(value);
      if (record is! Map ||
          record['binding'] != binding ||
          record['value'] is! String) {
        return '';
      }
      if (legacy != null) await prefs.remove(key);
      return record['value'] as String;
    }
    if (legacy == null || legacy.isEmpty) return '';
    await write(prefs, key, legacy, binding: binding);
    return legacy;
  }

  Future<void> remove(SharedPreferences prefs, String key) async {
    if (prefs.getBool(_marker(key)) == true) {
      await _storage.delete(key: key);
      if (await _storage.read(key: key) != null) throw StateError('旧凭据尚未移除');
    }
    await prefs.remove(key);
    await prefs.remove(_marker(key));
  }

  Future<void> write(SharedPreferences prefs, String key, String value,
      {String binding = ''}) async {
    final record = jsonEncode({'binding': binding, 'value': value});
    await _storage.write(key: key, value: record);
    if (await _storage.read(key: key) != record) throw StateError('凭据安全保存失败');
    if (!await prefs.setBool(_marker(key), true)) throw StateError('凭据状态保存失败');
    if (!await prefs.remove(key)) throw StateError('旧凭据尚未移除');
  }
}
