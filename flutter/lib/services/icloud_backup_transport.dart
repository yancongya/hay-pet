import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

bool get iCloudBackupSupported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

class ICloudBackupTransport {
  const ICloudBackupTransport();
  static const channel = MethodChannel('heypet/icloud_backup');
  void _check() {
    if (!iCloudBackupSupported) throw UnsupportedError('iCloud 仅支持 iOS');
  }

  Future<void> test() async {
    _check();
    await channel.invokeMethod<void>('test');
  }

  Future<List<Map<String, dynamic>>> list() async {
    _check();
    final result = await channel.invokeMethod<List<dynamic>>('list');
    return (result ?? [])
        .map((v) => Map<String, dynamic>.from(v as Map))
        .toList();
  }

  Future<void> put(String name, Uint8List bytes) async {
    _check();
    await channel.invokeMethod<void>('upload', {'name': name, 'bytes': bytes});
  }

  Future<Uint8List> get(String name) async {
    _check();
    final data =
        await channel.invokeMethod<Uint8List>('download', {'name': name});
    if (data == null || data.isEmpty) {
      throw const FormatException('iCloud 备份为空');
    }
    return data;
  }
}
