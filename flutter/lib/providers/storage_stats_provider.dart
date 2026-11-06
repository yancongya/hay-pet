import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/local_storage_stats.dart';
import '../models/storage_stats.dart';
import '../utils/media_cleanup.dart';
import 'account_storage_providers.dart';
import 'session_providers.dart';
import 'local_storage_stats_factory.dart'
    if (dart.library.io) 'local_storage_stats_factory_io.dart' as local_factory;

final localStorageMeasurementProvider =
    Provider<Future<LocalStorageStats?> Function()>((ref) {
  return local_factory.createLocalStorageMeasurement(ref);
});

final accountStorageStatsProvider =
    FutureProvider.autoDispose<AccountStorageStats?>((ref) async {
  final session = ref.watch(sessionProvider);
  final client = ref.watch(accountApiClientProvider);
  final scope = ref.watch(accountStorageScopeProvider);
  var active = true;
  ref.onDispose(() => active = false);
  bool isCurrent() =>
      active &&
      identical(ref.read(sessionProvider), session) &&
      identical(ref.read(accountApiClientProvider), client);

  if (session.loading ||
      !session.isReal ||
      session.token == null ||
      session.token!.isEmpty ||
      !scope.isAccount ||
      !scope.isUsable) {
    return null;
  }
  try {
    final data = await client.get('/storage/me');
    if (!isCurrent()) return null;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid account storage response');
    }
    final stats = AccountStorageStats.fromJson(data);
    if (stats.userId != scope.userId) {
      throw const FormatException('Account storage owner mismatch');
    }
    return stats;
  } catch (_) {
    if (!isCurrent()) return null;
    rethrow;
  }
});

final localStorageStatsProvider =
    FutureProvider.autoDispose<LocalStorageStats?>((ref) async {
  final session = ref.watch(sessionProvider);
  final client = ref.watch(accountApiClientProvider);
  final scope = ref.watch(accountStorageScopeProvider);
  var active = true;
  ref.onDispose(() => active = false);
  bool isCurrent() =>
      active &&
      identical(ref.read(sessionProvider), session) &&
      identical(ref.read(accountApiClientProvider), client);

  if (session.loading || session.isDemo || !scope.isUsable) return null;
  try {
    final measure = ref.watch(localStorageMeasurementProvider);
    final stats = await measure();
    if (!isCurrent()) return null;
    if (stats != null && stats.namespace != scope.namespace) {
      throw const FormatException('Local storage owner mismatch');
    }
    return stats;
  } catch (_) {
    if (!isCurrent()) return null;
    rethrow;
  }
});

final orphanMediaScanProvider =
    FutureProvider.autoDispose<OrphanMediaScanResult>((ref) async {
  final session = ref.watch(sessionProvider);
  final client = ref.watch(accountApiClientProvider);
  final scope = ref.watch(accountStorageScopeProvider);
  const unavailable = OrphanMediaScanResult(
    available: false,
    files: [],
    reason: '当前账号尚未验证，媒体文件保持不变',
  );
  var active = true;
  ref.onDispose(() => active = false);
  bool isCurrent() =>
      active &&
      identical(ref.read(sessionProvider), session) &&
      identical(ref.read(accountApiClientProvider), client);
  if (session.loading || session.isDemo || !scope.isUsable) return unavailable;
  try {
    // Visible record paths cannot authorize account-wide file deletion.
    final result = await scanOrphanMediaFiles(const <String>{},
        changeStore: ref.watch(syncChangeStoreProvider));
    return isCurrent() ? result : unavailable;
  } catch (_) {
    if (!isCurrent()) return unavailable;
    rethrow;
  }
});
