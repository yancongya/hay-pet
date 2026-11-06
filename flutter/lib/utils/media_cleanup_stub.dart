import 'media_cleanup_types.dart';
import '../services/sync_change_store.dart';

Future<OrphanMediaScanResult> scanOrphanMediaFiles(Set<String> referencedPaths,
    {SyncChangeStore? changeStore}) async {
  return const OrphanMediaScanResult(
    available: false,
    files: [],
    reason: '当前平台不能扫描本地媒体目录',
  );
}

Future<int> deleteOrphanMediaFiles(List<OrphanMediaFile> files,
    {SyncChangeStore? changeStore}) async {
  throw UnsupportedError('当前平台不支持本地媒体文件清理');
}
