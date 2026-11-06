/// Measured account database rows and media inputs, not allocated disk blocks.
class LocalStorageStats {
  const LocalStorageStats({
    required this.namespace,
    required this.structuredBytes,
    required this.indexedMediaBytes,
    required this.unindexedMediaBytes,
    required this.pendingMediaBytes,
    required this.fileCount,
    required this.unindexedFileCount,
    required this.missingFileCount,
    required this.unsafeEntryCount,
    required this.changedFileCount,
    required this.petMediaBytes,
    required this.measuredAt,
  });

  final String namespace;
  final int structuredBytes;
  final int indexedMediaBytes;
  final int unindexedMediaBytes;
  final int pendingMediaBytes;
  final int fileCount;
  final int unindexedFileCount;
  final int missingFileCount;
  final int unsafeEntryCount;
  final int changedFileCount;
  final Map<String, int> petMediaBytes;
  final DateTime measuredAt;

  int get mediaBytes => indexedMediaBytes + unindexedMediaBytes;
  int get totalBytes => structuredBytes + mediaBytes;
  bool get measurementComplete =>
      missingFileCount == 0 && unsafeEntryCount == 0 && changedFileCount == 0;
}
