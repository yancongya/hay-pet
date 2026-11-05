/// Only an entity-specific, validated push receipt can use these reasons.
bool isDefinitiveSyncRejection(String reason) => const {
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

bool isDefinitivePetDeletionRejection(String reason) =>
    isDefinitiveSyncRejection(reason) ||
    const {'older_than_existing', 'version_conflict'}.contains(reason);
