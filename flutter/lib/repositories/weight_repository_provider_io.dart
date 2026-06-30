import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../providers/database_providers.dart';
import 'api_weight_repository.dart';
import 'drift_weight_repository.dart';
import 'syncing_weight_repository.dart';
import 'weight_repository.dart';

WeightRepository createWeightRepository(Ref ref) {
  final apiClient = ApiClient();
  final local = DriftWeightRepository(ref.watch(databaseProvider));
  return SyncingWeightRepository(
    local: local,
    remote: ApiWeightRepository(apiClient),
    hasRemoteSession: apiClient.hasToken,
  );
}
