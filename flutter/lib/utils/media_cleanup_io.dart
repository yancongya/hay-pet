import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'media_cleanup_types.dart';

const _mediaExtensions = {
  '.jpg',
  '.jpeg',
  '.png',
  '.gif',
  '.webp',
  '.heic',
  '.mp4',
  '.mov',
  '.m4v',
  '.webm',
};

Future<OrphanMediaScanResult> scanOrphanMediaFiles(
  Set<String> referencedPaths,
) async {
  final documents = await getApplicationDocumentsDirectory();
  final root = documents.path;
  final normalizedReferences =
      referencedPaths.map(_normalizeReference).whereType<String>().toSet();
  final files = <OrphanMediaFile>[];

  await for (final entity in documents.list(recursive: true)) {
    if (entity is! File) continue;
    final filePath = entity.path;
    if (!_isMediaFile(filePath)) continue;
    if (normalizedReferences.contains(_normalizePath(filePath))) continue;
    if (normalizedReferences
        .contains(_normalizePath(p.relative(filePath, from: root)))) {
      continue;
    }
    final stat = await entity.stat();
    files.add(OrphanMediaFile(path: filePath, sizeBytes: stat.size));
  }

  files.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
  return OrphanMediaScanResult(available: true, files: files);
}

Future<int> deleteOrphanMediaFiles(List<OrphanMediaFile> files) async {
  var deleted = 0;
  final documents = await getApplicationDocumentsDirectory();
  final root = _normalizePath(documents.path);
  for (final item in files) {
    final normalized = _normalizePath(item.path);
    if (!normalized.startsWith(root)) continue;
    final file = File(item.path);
    if (!await file.exists()) continue;
    await file.delete();
    deleted += 1;
  }
  return deleted;
}

bool _isMediaFile(String filePath) {
  final extension = p.extension(filePath).toLowerCase();
  return _mediaExtensions.contains(extension);
}

String? _normalizeReference(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.startsWith('data:')) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
    return null;
  }
  if (uri != null && uri.scheme == 'file') {
    return _normalizePath(uri.toFilePath());
  }
  return _normalizePath(trimmed);
}

String _normalizePath(String value) {
  return p.normalize(value).replaceAll('\\', '/');
}
