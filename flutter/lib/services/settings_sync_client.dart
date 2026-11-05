import '../api/client.dart';
import 'account_settings_store.dart';
import 'sync_change_store.dart';

class SettingsSyncClient {
  const SettingsSyncClient(
      {required this.client,
      required this.store,
      required this.queue,
      required this.isCurrentSession});
  final ApiClient client;
  final AccountSettingsStore store;
  final SyncChangeStore queue;
  final bool Function() isCurrentSession;

  Future<void> refresh() async {
    _checkSession();
    final response = await client.get('/settings');
    _checkSession();
    if (response is! Map<String, dynamic>) {
      throw const FormatException('服务器设置响应无效，请重试');
    }
    await store.applyFieldSnapshot(response,
        changeStore: queue, isCurrentSession: isCurrentSession);
    _checkSession();
  }

  void _checkSession() {
    if (!isCurrentSession()) throw StateError('登录账号已变更，请重试');
  }
}
