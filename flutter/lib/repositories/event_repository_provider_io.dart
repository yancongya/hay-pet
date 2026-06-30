import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import 'api_event_repository.dart';
import 'drift_event_repository.dart';
import 'event_repository.dart';
import 'syncing_event_repository.dart';

EventRepository createEventRepository(Ref ref) {
  final apiClient = ApiClient();
  final local = DriftEventRepository(ref.watch(databaseProvider));
  return SyncingEventRepository(
    local: local,
    remote: ApiEventRepository(apiClient),
    hasRemoteSession: apiClient.hasToken,
  );
}
