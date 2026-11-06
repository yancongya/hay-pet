import 'media_cleanup_types.dart';
import '../services/drift_sync_change_store.dart';
import '../services/native_media_references.dart';
import '../services/native_pet_deletion_store.dart';
import '../services/sync_change_store.dart';

const _protectedReason = '媒体安全保护中：尚未确认草稿、待上传及保留数据的完整引用，暂不删除文件';

Future<OrphanMediaScanResult> scanOrphanMediaFiles(Set<String> referencedPaths,
    {SyncChangeStore? changeStore}) async {
  if (changeStore is DriftSyncChangeStore) {
    final references = await readNativeMediaReferences(changeStore.database,
        scope: changeStore.scope);
    if (!references.complete) {
      return const OrphanMediaScanResult(
          available: false,
          files: [],
          reason: '本机媒体引用核对未完成，已保留全部文件，请先检查同步队列和恢复数据');
    }
    if (await NativePetDeletionStore(changeStore.database).hasPending()) {
      return const OrphanMediaScanResult(
          available: false, files: [], reason: '仍有宠物删除恢复数据，暂不能清理快照中的媒体');
    }
    return const OrphanMediaScanResult(
        available: false,
        files: [],
        reason: '已核对本机已保存的媒体引用；草稿、播放及中断恢复保护尚未齐备，暂不删除文件');
  }
  // Visible records cannot prove account-wide absence of references. Do not
  // enumerate shared documents or accept caller paths as deletion authority.
  return const OrphanMediaScanResult(
      available: false, files: [], reason: _protectedReason);
}

Future<int> deleteOrphanMediaFiles(List<OrphanMediaFile> files,
    {SyncChangeStore? changeStore}) async {
  throw StateError(_protectedReason);
}
