import 'media_cleanup_types.dart';

Future<OrphanMediaScanResult> scanOrphanMediaFiles(
  Set<String> referencedPaths,
) async {
  return const OrphanMediaScanResult(
    available: false,
    files: [],
    reason: '当前平台不能扫描本地媒体目录',
  );
}

Future<int> deleteOrphanMediaFiles(List<OrphanMediaFile> files) async {
  return 0;
}
