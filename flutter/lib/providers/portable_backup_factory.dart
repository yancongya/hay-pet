import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/backup_export_package.dart';
import 'portable_backup_provider.dart';

PortableBackupAdapter createPortableBackupAdapter(Ref ref) =>
    const _UnavailableBackup();

class _UnavailableBackup implements PortableBackupAdapter {
  const _UnavailableBackup();
  @override
  bool get available => false;
  @override
  Future<HayPetBackupPackage> capture() async =>
      throw UnsupportedError('请在原生客户端备份完整本机数据');
  @override
  PortableRestorePreview preview(Uint8List bytes) =>
      throw UnsupportedError('请在原生客户端恢复完整本机数据');
}
