import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/backup_export_package.dart';
import 'portable_backup_factory.dart'
    if (dart.library.io) 'portable_backup_factory_io.dart';

class PortableRestorePreview {
  const PortableRestorePreview({required this.summary, required this.restore});
  final String summary;
  final Future<String> Function() restore;
}

abstract class PortableBackupAdapter {
  bool get available;
  Future<HayPetBackupPackage> capture();
  PortableRestorePreview preview(Uint8List bytes);
}

final portableBackupProvider =
    Provider<PortableBackupAdapter>((ref) => createPortableBackupAdapter(ref));
