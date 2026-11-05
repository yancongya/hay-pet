import '../models/sync_apply_result.dart';
import 'account_settings_store.dart';
import 'sync_change_store.dart';
import 'settings_field_protocol.dart';

class SyncPullApplier {
  const SyncPullApplier({
    Object? database,
    AccountSettingsStore? settingsStore,
    SyncChangeStore changeStore = const SyncChangeStore(),
    bool Function()? isCurrentSession,
  })  : _settingsStore = settingsStore,
        _changeStore = changeStore,
        _isCurrentSession = isCurrentSession;

  final AccountSettingsStore? _settingsStore;
  final SyncChangeStore _changeStore;
  final bool Function()? _isCurrentSession;

  void _checkSession() {
    if (_isCurrentSession?.call() == false) {
      throw StateError('Session changed; retry with the current account');
    }
  }

  Future<SyncApplySummary> applyChanges(List<dynamic> changes) async {
    _checkSession();
    var applied = 0;
    for (final change in changes.whereType<Map<String, dynamic>>()) {
      _checkSession();
      if (change['entity_type'] != 'settings') {
        continue;
      }
      final store = _settingsStore;
      if (store == null) {
        final id = change['entity_id'];
        final action = change['action'];
        final data = change['data'];
        if (id is String &&
            id.trim().isNotEmpty &&
            action is String &&
            (data == null || data is Map<String, dynamic>) &&
            scopedSettingsLeaves(id, action, data as Map<String, dynamic>?,
                    SettingsFieldMetadata())
                .isEmpty) {
          continue;
        }
        throw StateError('设置同步需要账号范围的设置存储');
      }
      final didApply = await store.applySettingsChange(change,
          changeStore: _changeStore, isCurrentSession: _isCurrentSession);
      _checkSession();
      if (didApply) {
        applied++;
      }
    }
    _checkSession();
    return SyncApplySummary(
        applied: applied, skipped: changes.length - applied);
  }
}
