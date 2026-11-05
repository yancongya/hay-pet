import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/media_access_service.dart';
import 'native_media_providers.dart';

MediaLocalReaders? createMediaLocalReaders(Ref ref) {
  final store = ref.watch(nativeMediaStoreProvider);
  return (readUrl: store.readLocalUrl, readBytes: store.readLocalBytes);
}
