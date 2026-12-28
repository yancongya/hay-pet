import 'dart:typed_data';

class HayPetBackupPackage {
  const HayPetBackupPackage({
    required this.fileName,
    required this.bytes,
    required this.mimeType,
    required this.recordCount,
    required this.attachmentCount,
  });

  final String fileName;
  final Uint8List bytes;
  final String mimeType;
  final int recordCount;
  final int attachmentCount;
}
