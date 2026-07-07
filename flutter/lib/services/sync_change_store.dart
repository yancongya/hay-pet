import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/sync_change.dart';

class SyncChangeStore {
  const SyncChangeStore();

  static const _queueKey = 'sync.pending_changes.v1';

  Future<List<PendingSyncChange>> listPending() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_queueKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(PendingSyncChange.fromJson)
          .where(
            (change) =>
                change.localId.isNotEmpty &&
                change.entityType.isNotEmpty &&
                change.entityId.isNotEmpty,
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<int> countPending() async {
    final changes = await listPending();
    return changes.length;
  }

  Future<void> enqueue(PendingSyncChange change) async {
    final changes = await listPending();
    final withoutSameEntity = changes
        .where(
          (item) =>
              item.entityType != change.entityType ||
              item.entityId != change.entityId,
        )
        .toList();
    await replaceAll([...withoutSameEntity, change]);
  }

  Future<void> replaceAll(List<PendingSyncChange> changes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _queueKey,
      jsonEncode(changes.map((change) => change.toJson()).toList()),
    );
    await prefs.setInt('sync.pending_count', changes.length);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_queueKey);
    await prefs.setInt('sync.pending_count', 0);
  }
}
