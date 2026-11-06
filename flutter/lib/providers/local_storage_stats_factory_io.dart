import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/local_storage_stats.dart';
import 'native_media_providers.dart';

Future<LocalStorageStats?> Function() createLocalStorageMeasurement(Ref ref) {
  final store = ref.watch(nativeMediaStoreProvider);
  return store.measureStorage;
}
