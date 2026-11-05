import 'media_cleanup_stub.dart' if (dart.library.io) 'media_cleanup_io.dart'
    as media_cleanup;
export 'media_cleanup_types.dart';

import 'media_cleanup_types.dart';
import '../services/sync_change_store.dart';

Future<OrphanMediaScanResult> scanOrphanMediaFiles(Set<String> referencedPaths,
    {SyncChangeStore? changeStore}) {
  return media_cleanup.scanOrphanMediaFiles(referencedPaths,
      changeStore: changeStore);
}

Future<int> deleteOrphanMediaFiles(List<OrphanMediaFile> files,
    {SyncChangeStore? changeStore}) {
  return media_cleanup.deleteOrphanMediaFiles(files, changeStore: changeStore);
}
