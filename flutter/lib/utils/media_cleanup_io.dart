import 'media_cleanup_types.dart';
import '../services/drift_sync_change_store.dart';
import '../services/native_media_store.dart';
import '../services/sync_change_store.dart';

const _protectedReason = '媒体安全保护中：尚未确认草稿、待上传及保留数据的完整引用，暂不删除文件';

Future<OrphanMediaScanResult> scanOrphanMediaFiles(Set<String> referencedPaths,
    {SyncChangeStore? changeStore}) async {
  if (changeStore is DriftSyncChangeStore) {
    return changeStore.nativeMedia.scanForCleanup();
  }
  // Visible records cannot prove account-wide absence of references. Do not
  // enumerate shared documents or accept caller paths as deletion authority.
  return const OrphanMediaScanResult(
      available: false, files: [], reason: _protectedReason);
}

Future<int> deleteOrphanMediaFiles(List<OrphanMediaFile> files,
    {SyncChangeStore? changeStore}) async {
  if (changeStore is DriftSyncChangeStore) {
    return changeStore.nativeMedia.collectMedia(files);
  }
  throw StateError(_protectedReason);
}
