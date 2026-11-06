import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/media_access_service.dart';
import '../services/media_use.dart';
import '../services/native_media_store.dart';
import 'native_media_providers.dart';

MediaLocalReaders? createMediaLocalReaders(Ref ref) {
  final store = ref.watch(nativeMediaStoreProvider);
  return (readUrl: store.readLocalUrl, readBytes: store.readLocalBytes);
}

MediaUseFactory createMediaUseFactory(Ref ref) =>
    ref.watch(nativeMediaStoreProvider).beginUse;
