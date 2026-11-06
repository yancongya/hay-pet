import '../api/client.dart';
import '../models/sync_change.dart';
import 'sync_change_store.dart';
import 'sync_engine.dart';
import 'sync_rejection.dart';

typedef PushCreation = Future<void> Function(PendingSyncChange creation);

/// Includes local preparation and first-result reconciliation in the push gate.
Future<T> runRecordCreation<T>(ApiClient client, SyncChangeStore store,
        Future<T> Function(PushCreation push) create,
        {bool Function()? isCurrentSession}) =>
    SyncEngine(
      apiClient: client,
      store: store,
      isCurrentSession: isCurrentSession,
    ).withPushLock((push) => create((creation) async {
          var submitted = false;
          final SyncPushSummary summary;
          try {
            summary = await push(
                localIds: {creation.localId},
                onSubmitted: (batch) {
                  submitted |=
                      batch.any((item) => item.localId == creation.localId);
                });
          } catch (error) {
            if (isCurrentSession?.call() == false) rethrow;
            // A failed parent request is not evidence that this newly saved
            // child was rejected, or even attempted. Preserve its exact outbox.
            if (!submitted && error is! StateError) {
              throw RecordCreationUnconfirmed(cause: error);
            }
            rethrow;
          }
          final result = summary.results
              .where((result) =>
                  result.entityType == creation.entityType &&
                  result.entityId == creation.entityId)
              .firstOrNull;
          if (result?.isRejected == true) {
            throw RecordCreationRejected(result!.reason ?? '服务器未接受该记录');
          }
          if (result?.isDeferred == true) {
            throw const RecordCreationUnconfirmed();
          }
          if (result == null &&
              (await store.listPending())
                  .any((change) => change.localId == creation.localId)) {
            throw const RecordCreationUnconfirmed();
          }
        }));

class RecordCreationUnconfirmed extends FormatException {
  const RecordCreationUnconfirmed({this.cause}) : super('服务器尚未确认该记录，将使用同一记录重试');

  final Object? cause;
}

class RecordCreationRejected extends ApiException {
  RecordCreationRejected(this.reason) : super(statusCode: 422, message: reason);

  final String reason;
  bool get isDefinitive => isDefinitiveSyncRejection(reason);
}
