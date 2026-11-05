import '../api/client.dart';
import '../models/sync_change.dart';
import 'sync_change_store.dart';
import 'sync_engine.dart';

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
          final summary = await push(localIds: {creation.localId});
          final result = summary.results
              .where((result) =>
                  result.entityType == creation.entityType &&
                  result.entityId == creation.entityId)
              .firstOrNull;
          if (result?.isRejected == true) {
            throw RecordCreationRejected(result!.reason ?? '服务器未接受该记录');
          }
          if (result == null &&
              (await store.listPending())
                  .any((change) => change.localId == creation.localId)) {
            throw const RecordCreationUnconfirmed();
          }
        }));

class RecordCreationUnconfirmed extends FormatException {
  const RecordCreationUnconfirmed() : super('服务器尚未确认该记录，将使用同一记录重试');
}

class RecordCreationRejected extends ApiException {
  RecordCreationRejected(this.reason) : super(statusCode: 422, message: reason);

  final String reason;
  bool get isDefinitive => const {
        'invalid_record_payload',
        'pet_not_found',
        'record_not_found',
        'account_mismatch',
        'entity_id_mismatch',
        'pet_id_mismatch',
        'device_revoked',
        'unsupported_entity_type',
        'unsupported_action',
        'record_deleted',
        'invalid_photo_payload',
        'photo_not_found',
        'photo_identity_mismatch',
        'photo_url_not_syncable',
        'photo_storage_key_mismatch',
        'photo_media_not_found',
        'photo_not_record_attachment',
        'photo_canonical_id_mismatch',
        'photo_deleted',
        'invalid_pet_payload',
        'pet_deleted',
        'invalid_user_tag_payload',
        'Tag not found',
        'Deleted tag ids cannot be reused',
        'Tag id already exists',
        'An active tag with this name already exists',
      }.contains(reason);
}
