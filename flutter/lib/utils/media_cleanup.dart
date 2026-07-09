import 'media_cleanup_stub.dart' if (dart.library.io) 'media_cleanup_io.dart'
    as media_cleanup;
export 'media_cleanup_types.dart';

import 'media_cleanup_types.dart';

Future<OrphanMediaScanResult> scanOrphanMediaFiles(
    Set<String> referencedPaths) {
  return media_cleanup.scanOrphanMediaFiles(referencedPaths);
}

Future<int> deleteOrphanMediaFiles(List<OrphanMediaFile> files) {
  return media_cleanup.deleteOrphanMediaFiles(files);
}
