class OrphanMediaScanResult {
  const OrphanMediaScanResult({
    required this.available,
    required this.files,
    this.reason,
  });

  final bool available;
  final List<OrphanMediaFile> files;
  final String? reason;

  int get count => files.length;
  int get totalBytes =>
      files.fold<int>(0, (total, file) => total + file.sizeBytes);
}

class OrphanMediaFile {
  const OrphanMediaFile({
    required this.path,
    required this.sizeBytes,
  });

  final String path;
  final int sizeBytes;
}
