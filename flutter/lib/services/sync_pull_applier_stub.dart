import '../models/sync_apply_result.dart';
import 'account_settings_store.dart';
import 'sync_change_store.dart';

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
      if (change['entity_type'] != 'settings' ||
          !const {'create', 'update'}.contains(change['action'])) {
        continue;
      }
      final id = change['entity_id'];
      if (id is! String || id.trim().isEmpty) {
        throw const FormatException('Invalid pulled settings identity');
      }
      final data = change['data'];
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Invalid pulled settings data');
      }
      final patch = AccountSettingsStore.normalizePatch(data);
      // Unknown-only settings are forward-compatible skips, not pending work.
      if (patch.isEmpty) continue;
      final store = _settingsStore;
      if (store == null) {
        throw StateError(
            'Settings pull requires an account-scoped settings store');
      }
      final didApply = await store.applyRemote(patch,
          changeStore: _changeStore, isCurrentSession: _isCurrentSession);
      _checkSession();
      if (didApply) {
        applied++;
      } else {
        // A deferred settings page must not advance the Web cursor either.
        throw StateError('设置尚有待同步的本地更改，请先推送后重试');
      }
    }
    _checkSession();
    return SyncApplySummary(
        applied: applied, skipped: changes.length - applied);
  }
}
