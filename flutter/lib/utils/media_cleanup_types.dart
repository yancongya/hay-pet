class OrphanMediaScanResult {
  const OrphanMediaScanResult({
    required this.available,
    required this.files,
    this.reason,
    this.protectedCount = 0,
  });

  final bool available;
  final List<OrphanMediaFile> files;
  final String? reason;
  final int protectedCount;

  int get count => files.length;
  int get totalBytes =>
      files.fold<int>(0, (total, file) => total + file.sizeBytes);
}

class OrphanMediaFile {
  const OrphanMediaFile({
    required this.path,
    required this.sizeBytes,
    this.mediaId,
    this.namespace,
    this.fingerprint,
  });

  final String path;
  final int sizeBytes;
  final String? mediaId;
  final String? namespace;
  final String? fingerprint;
}
