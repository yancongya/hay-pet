import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final context in ['first', 'second']) {
    testWidgets('idle serializers progress in the $context widget zone',
        (tester) async {
      int? count;
      SyncPushSummary? summary;
      final errors = <Object>[];
      const SyncChangeStore().countPending().then<void>(
          (value) => count = value,
          onError: (Object error) => errors.add(error));
      // Isolate the engine tail from the store tail so each is checked directly.
      SyncEngine(apiClient: ApiClient(), store: const _EmptyStore())
          .pushPending()
          .then<void>((value) => summary = value,
              onError: (Object error) => errors.add(error));
      await tester.pump();

      expect(errors, isEmpty);
      expect({'count': count, 'accepted': summary?.accepted},
          {'count': 0, 'accepted': 0});
    });
  }
}

class _EmptyStore extends SyncChangeStore {
  const _EmptyStore();

  @override
  Future<List<PendingSyncChange>> listPending() async => [];
}
