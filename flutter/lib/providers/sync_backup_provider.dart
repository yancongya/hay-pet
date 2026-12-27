import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../api/client.dart';
import '../models/sync_change.dart';
import '../services/cloud_backup_service.dart';
import '../services/device_registration_service.dart';
import '../services/settings_field_protocol.dart';
import '../services/sync_engine.dart';
import '../services/sync_pull_applier.dart';
import 'user_tag_providers.dart';
import '../services/sync_realtime_service.dart';
import '../utils/backup_export_package.dart';
import '../utils/user_facing_error.dart';
import 'data_mode_provider.dart';
import 'cloud_account_provider.dart';
import 'event_providers.dart';
import 'expense_providers.dart';
import 'pet_providers.dart';
import 'photo_providers.dart';
import 'session_providers.dart';
import 'settings_providers.dart';
import 'account_storage_providers.dart';
import 'remote_pet_deletion_recovery_provider.dart';
import 'sync_pull_applier_factory.dart'
    if (dart.library.io) 'sync_pull_applier_factory_io.dart';
import 'weight_providers.dart';

enum SyncServiceMode { local, backup, cloud }

enum BackupServiceMode { webdav, s3, supabase }

class BackupServiceConfig {
  const BackupServiceConfig({
    this.webdavUrl = '',
    this.webdavUsername = '',
    this.webdavPassword = '',
    this.webdavRemotePath = '/HayPet',
    this.s3Endpoint = '',
    this.s3Region = '',
    this.s3Bucket = '',
    this.s3AccessKey = '',
    this.s3SecretKey = '',
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.supabaseBucket = '',
  });

  final String webdavUrl;
  final String webdavUsername;
  final String webdavPassword;
  final String webdavRemotePath;
  final String s3Endpoint;
  final String s3Region;
  final String s3Bucket;
  final String s3AccessKey;
  final String s3SecretKey;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String supabaseBucket;

  bool get webdavConfigured =>
      webdavUrl.trim().isNotEmpty &&
      webdavUsername.trim().isNotEmpty &&
      webdavPassword.trim().isNotEmpty;
  bool get s3Configured =>
      s3Endpoint.trim().isNotEmpty &&
      s3Bucket.trim().isNotEmpty &&
      s3AccessKey.trim().isNotEmpty &&
      s3SecretKey.trim().isNotEmpty;
  bool get supabaseConfigured =>
      supabaseUrl.trim().isNotEmpty &&
      supabaseAnonKey.trim().isNotEmpty &&
      supabaseBucket.trim().isNotEmpty;

  bool isConfigured(BackupServiceMode mode) {
    return switch (mode) {
      BackupServiceMode.webdav => webdavConfigured,
      BackupServiceMode.s3 => s3Configured,
      BackupServiceMode.supabase => supabaseConfigured,
    };
  }

  String summary(BackupServiceMode mode) {
    return switch (mode) {
      BackupServiceMode.webdav => webdavConfigured
          ? '${_maskEndpoint(webdavUrl)} · ${webdavRemotePath.trim().isEmpty ? '/HayPet' : webdavRemotePath}'
          : '自定义 WebDAV 地址、账号和远端路径',
      BackupServiceMode.s3 => s3Configured
          ? '${_maskEndpoint(s3Endpoint)} · $s3Bucket'
          : '自定义 S3 Endpoint、Bucket 和凭证',
      BackupServiceMode.supabase => supabaseConfigured
          ? '${_maskEndpoint(supabaseUrl)} · $supabaseBucket'
          : '自定义 Supabase URL、Anon Key 和 Bucket',
    };
  }
}

class BackupRunSummary {
  const BackupRunSummary({
    required this.id,
    required this.status,
    this.fileSize,
    this.errorMessage,
    this.startedAt,
    this.completedAt,
  });

  final String id;
  final String status;
  final int? fileSize;
  final String? errorMessage;
  final DateTime? startedAt;
  final DateTime? completedAt;

  factory BackupRunSummary.fromJson(Map<String, dynamic> json) {
    return BackupRunSummary(
      id: json['id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'unknown',
      fileSize: json['file_size'] as int?,
      errorMessage: json['error_message'] as String?,
      startedAt: DateTime.tryParse(json['started_at']?.toString() ?? ''),
      completedAt: DateTime.tryParse(json['completed_at']?.toString() ?? ''),
    );
  }
}

class SyncBackupState {
  const SyncBackupState({
    this.serviceMode = SyncServiceMode.local,
    this.backupServiceMode = BackupServiceMode.webdav,
    this.backupConfig = const BackupServiceConfig(),
    this.autoSync = false,
    this.loading = true,
    this.syncing = false,
    this.pushing = false,
    this.runningBackup = false,
    this.testingBackup = false,
    this.uploadingBackup = false,
    this.error,
    this.lastSyncAt,
    this.lastBackupAt,
    this.lastBackupFileName,
    this.lastPulledChanges,
    this.lastAppliedChanges,
    this.lastApplySkipped,
    this.lastSyncHasMore = false,
    this.lastSyncCursor,
    this.pendingLocalChanges = 0,
    this.lastPushAt,
    this.lastPushAccepted,
    this.lastPushRejected,
    this.lastPushSkipped,
    this.lastPushResults = const [],
    this.realtime = const SyncRealtimeState(),
    this.backups = const [],
  });

  final SyncServiceMode serviceMode;
  final BackupServiceMode backupServiceMode;
  final BackupServiceConfig backupConfig;
  final bool autoSync;
  final bool loading;
  final bool syncing;
  final bool pushing;
  final bool runningBackup;
  final bool testingBackup;
  final bool uploadingBackup;
  final String? error;
  final DateTime? lastSyncAt;
  final DateTime? lastBackupAt;
  final String? lastBackupFileName;
  final int? lastPulledChanges;
  final int? lastAppliedChanges;
  final int? lastApplySkipped;
  final bool lastSyncHasMore;
  final int? lastSyncCursor;
  final int pendingLocalChanges;
  final DateTime? lastPushAt;
  final int? lastPushAccepted;
  final int? lastPushRejected;
  final int? lastPushSkipped;
  final List<SyncPushResultDetail> lastPushResults;
  final SyncRealtimeState realtime;
  final List<BackupRunSummary> backups;

  int get lastPushDeferred =>
      lastPushResults.where((result) => result.isDeferred).length;
  bool get hasUnfinishedPush =>
      pendingLocalChanges > 0 ||
      lastPushDeferred > 0 ||
      (lastPushRejected ?? 0) > 0;

  SyncBackupState copyWith({
    SyncServiceMode? serviceMode,
    BackupServiceMode? backupServiceMode,
    BackupServiceConfig? backupConfig,
    bool? autoSync,
    bool? loading,
    bool? syncing,
    bool? pushing,
    bool? runningBackup,
    bool? testingBackup,
    bool? uploadingBackup,
    String? error,
    DateTime? lastSyncAt,
    DateTime? lastBackupAt,
    String? lastBackupFileName,
    int? lastPulledChanges,
    int? lastAppliedChanges,
    int? lastApplySkipped,
    bool? lastSyncHasMore,
    int? lastSyncCursor,
    int? pendingLocalChanges,
    DateTime? lastPushAt,
    int? lastPushAccepted,
    int? lastPushRejected,
    int? lastPushSkipped,
    List<SyncPushResultDetail>? lastPushResults,
    SyncRealtimeState? realtime,
    List<BackupRunSummary>? backups,
    bool resetPull = false,
    bool resetPush = false,
  }) {
    return SyncBackupState(
      serviceMode: serviceMode ?? this.serviceMode,
      backupServiceMode: backupServiceMode ?? this.backupServiceMode,
      backupConfig: backupConfig ?? this.backupConfig,
      autoSync: autoSync ?? this.autoSync,
      loading: loading ?? this.loading,
      syncing: syncing ?? this.syncing,
      pushing: pushing ?? this.pushing,
      runningBackup: runningBackup ?? this.runningBackup,
      testingBackup: testingBackup ?? this.testingBackup,
      uploadingBackup: uploadingBackup ?? this.uploadingBackup,
      error: error,
      lastSyncAt: resetPull ? null : lastSyncAt ?? this.lastSyncAt,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      lastBackupFileName: lastBackupFileName ?? this.lastBackupFileName,
      lastPulledChanges:
          resetPull ? null : lastPulledChanges ?? this.lastPulledChanges,
      lastAppliedChanges:
          resetPull ? null : lastAppliedChanges ?? this.lastAppliedChanges,
      lastApplySkipped:
          resetPull ? null : lastApplySkipped ?? this.lastApplySkipped,
      lastSyncHasMore:
          resetPull ? false : lastSyncHasMore ?? this.lastSyncHasMore,
      lastSyncCursor: resetPull ? null : lastSyncCursor ?? this.lastSyncCursor,
      pendingLocalChanges: pendingLocalChanges ?? this.pendingLocalChanges,
      lastPushAt: resetPush ? null : lastPushAt ?? this.lastPushAt,
      lastPushAccepted:
          resetPush ? null : lastPushAccepted ?? this.lastPushAccepted,
      lastPushRejected:
          resetPush ? null : lastPushRejected ?? this.lastPushRejected,
      lastPushSkipped:
          resetPush ? null : lastPushSkipped ?? this.lastPushSkipped,
      lastPushResults:
          resetPush ? const [] : lastPushResults ?? this.lastPushResults,
      realtime: realtime ?? this.realtime,
      backups: backups ?? this.backups,
    );
  }
}

class SyncBackupNotifier extends StateNotifier<SyncBackupState> {
  SyncBackupNotifier(this._ref)
      : _channelFactory = _ref.read(syncRealtimeChannelFactoryProvider),
        _apiBaseUrl = _ref.read(accountApiClientProvider).baseUrl,
        super(const SyncBackupState()) {
    load();
  }

  final Ref _ref;
  final String _apiBaseUrl;
  final WebSocketChannel Function(Uri) _channelFactory;
  final CloudBackupService _cloudBackupService = const CloudBackupService();
  int _realtimeRevision = 0;
  int _autoSyncRevision = 0;
  int _pushRevision = 0;
  Timer? _accountRecoveryTimer;
  int _accountRecoveryAttempt = 0;
  int _accountRecoveryRevision = 0;
  bool _recoverPending = false;
  _SyncPullRun? _pull;
  late final SyncRealtimeService _realtimeService = SyncRealtimeService(
    apiBaseUrl: _apiBaseUrl,
    channelFactory: _channelFactory,
    onStateChanged: (realtime, token) {
      if (!mounted || _ref.read(sessionProvider).token != token) return;
      state = state.copyWith(realtime: realtime, error: state.error);
      if (realtime.authCloseCode != null) {
        _ref.read(cloudAccountProvider.notifier).reportFailure(ApiException(
              statusCode: realtime.authCloseCode == 4003 ? 403 : 401,
              message: realtime.error!,
            ));
      } else if (realtime.status == SyncRealtimeStatus.error &&
          !realtime.isAuthenticationRejected &&
          _ref.read(cloudAccountProvider).status !=
              CloudAccountStatus.checking) {
        // A browser can hide an unauthorized handshake behind close code 1006.
        unawaited(_ref.read(cloudAccountProvider.notifier).verify());
      }
    },
    onRemoteChange: () async {
      if (!mounted || !state.autoSync || state.loading) return;
      await pullChanges(automatic: true);
    },
  );

  @override
  void dispose() {
    _resetAccountRecovery();
    super.dispose();
    _realtimeService.dispose();
  }

  void _resetAccountRecovery() {
    _accountRecoveryTimer?.cancel();
    _accountRecoveryTimer = null;
    _accountRecoveryAttempt = 0;
    _recoverPending = false;
    ++_accountRecoveryRevision;
  }

  void _scheduleAccountRecovery(CloudAccountState account) {
    if (!mounted || !state.autoSync || state.loading || !account.retryable) {
      return;
    }
    final session = _ref.read(sessionProvider);
    if (!session.isReal || session.loading) return;
    _recoverPending = true;
    if (_accountRecoveryTimer?.isActive ?? false) return;
    final revision = _accountRecoveryRevision;
    final delay =
        _ref.read(syncAccountRecoveryDelayProvider)(_accountRecoveryAttempt++);
    _accountRecoveryTimer = Timer(delay, () {
      _accountRecoveryTimer = null;
      if (!mounted ||
          revision != _accountRecoveryRevision ||
          !state.autoSync ||
          !identical(_ref.read(sessionProvider), session)) {
        return;
      }
      final current = _ref.read(cloudAccountProvider);
      if (current.status == CloudAccountStatus.unavailable &&
          current.retryable) {
        unawaited(_ref.read(cloudAccountProvider.notifier).verify());
      }
    });
  }

  Future<void> _resumePendingAfterRecovery() async {
    final session = _ref.read(sessionProvider);
    final revision = _accountRecoveryRevision;
    bool isCurrent() =>
        mounted &&
        revision == _accountRecoveryRevision &&
        state.autoSync &&
        identical(_ref.read(sessionProvider), session) &&
        _ref.read(cloudAccountProvider).isConnected;
    if (!isCurrent()) return;
    // The existing push gate and durable outbox own all reconciliation. Never
    // clear or recreate queued changes just because transport recovered.
    try {
      final pending = await _ref.read(syncChangeStoreProvider).countPending();
      if (!isCurrent()) return;
      var drained = pending == 0;
      if (pending > 0 && !state.pushing) {
        drained = await pushChanges(automatic: true);
      }
      if (isCurrent()) {
        await configureRealtime();
        // A verified account is not yet a recovered transport. Keep the
        // backoff across failed pushes, advancing until reconciliation succeeds.
        if (isCurrent() && drained) _accountRecoveryAttempt = 0;
      }
    } catch (error) {
      if (isCurrent()) state = state.copyWith(error: _syncErrorMessage(error));
    }
  }

  Future<void> load() async {
    final session = _ref.read(sessionProvider);
    final store = _ref.read(syncChangeStoreProvider);
    final autoSyncRevision = _autoSyncRevision;
    final prefs = await SharedPreferences.getInstance();
    final autoSync = prefs.getBool('auto_sync') ?? false;
    var pendingLocalChanges = 0;
    String? queueError;
    try {
      pendingLocalChanges = await store.countPending();
    } catch (error) {
      if (!session.loading && session.isReal) {
        queueError = _syncErrorMessage(error);
      }
    }
    if (!mounted || !identical(_ref.read(sessionProvider), session)) return;
    final mode = _modeFromValue(prefs.getString('sync_service_mode'));
    final backupMode =
        _backupModeFromValue(prefs.getString('backup_service_mode'));
    final backupConfig = BackupServiceConfig(
      webdavUrl: prefs.getString('backup.webdav.url') ?? '',
      webdavUsername: prefs.getString('backup.webdav.username') ?? '',
      webdavPassword: prefs.getString('backup.webdav.password') ?? '',
      webdavRemotePath:
          prefs.getString('backup.webdav.remote_path') ?? '/HayPet',
      s3Endpoint: prefs.getString('backup.s3.endpoint') ?? '',
      s3Region: prefs.getString('backup.s3.region') ?? '',
      s3Bucket: prefs.getString('backup.s3.bucket') ?? '',
      s3AccessKey: prefs.getString('backup.s3.access_key') ?? '',
      s3SecretKey: prefs.getString('backup.s3.secret_key') ?? '',
      supabaseUrl: prefs.getString('backup.supabase.url') ?? '',
      supabaseAnonKey: prefs.getString('backup.supabase.anon_key') ?? '',
      supabaseBucket: prefs.getString('backup.supabase.bucket') ?? '',
    );
    state = state.copyWith(
      serviceMode: mode,
      backupServiceMode: backupMode,
      backupConfig: backupConfig,
      autoSync:
          autoSyncRevision == _autoSyncRevision ? autoSync : state.autoSync,
      pendingLocalChanges: pendingLocalChanges,
      loading: false,
      error: queueError,
    );
    if (state.autoSync) {
      final account = _ref.read(cloudAccountProvider);
      if (account.status == CloudAccountStatus.unavailable &&
          account.retryable) {
        _scheduleAccountRecovery(account);
      } else {
        await configureRealtime();
      }
    }
  }

  Future<void> setServiceMode(SyncServiceMode mode) async {
    if (state.serviceMode == mode) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sync_service_mode', mode.name);
    state = state.copyWith(serviceMode: mode, error: null);
  }

  Future<void> setBackupServiceMode(BackupServiceMode mode) async {
    if (state.backupServiceMode == mode) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('backup_service_mode', mode.name);
    state = state.copyWith(backupServiceMode: mode, error: null);
  }

  Future<void> saveWebDavConfig({
    required String url,
    required String username,
    required String password,
    required String remotePath,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('backup.webdav.url', url.trim());
    await prefs.setString('backup.webdav.username', username.trim());
    await prefs.setString('backup.webdav.password', password.trim());
    await prefs.setString(
      'backup.webdav.remote_path',
      remotePath.trim().isEmpty ? '/HayPet' : remotePath.trim(),
    );
    await prefs.setString('backup_service_mode', BackupServiceMode.webdav.name);
    state = state.copyWith(
      backupServiceMode: BackupServiceMode.webdav,
      backupConfig: BackupServiceConfig(
        webdavUrl: url.trim(),
        webdavUsername: username.trim(),
        webdavPassword: password.trim(),
        webdavRemotePath:
            remotePath.trim().isEmpty ? '/HayPet' : remotePath.trim(),
        s3Endpoint: state.backupConfig.s3Endpoint,
        s3Region: state.backupConfig.s3Region,
        s3Bucket: state.backupConfig.s3Bucket,
        s3AccessKey: state.backupConfig.s3AccessKey,
        s3SecretKey: state.backupConfig.s3SecretKey,
        supabaseUrl: state.backupConfig.supabaseUrl,
        supabaseAnonKey: state.backupConfig.supabaseAnonKey,
        supabaseBucket: state.backupConfig.supabaseBucket,
      ),
      error: null,
    );
  }

  Future<void> saveS3Config({
    required String endpoint,
    required String region,
    required String bucket,
    required String accessKey,
    required String secretKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('backup.s3.endpoint', endpoint.trim());
    await prefs.setString('backup.s3.region', region.trim());
    await prefs.setString('backup.s3.bucket', bucket.trim());
    await prefs.setString('backup.s3.access_key', accessKey.trim());
    await prefs.setString('backup.s3.secret_key', secretKey.trim());
    await prefs.setString('backup_service_mode', BackupServiceMode.s3.name);
    state = state.copyWith(
      backupServiceMode: BackupServiceMode.s3,
      backupConfig: BackupServiceConfig(
        webdavUrl: state.backupConfig.webdavUrl,
        webdavUsername: state.backupConfig.webdavUsername,
        webdavPassword: state.backupConfig.webdavPassword,
        webdavRemotePath: state.backupConfig.webdavRemotePath,
        s3Endpoint: endpoint.trim(),
        s3Region: region.trim(),
        s3Bucket: bucket.trim(),
        s3AccessKey: accessKey.trim(),
        s3SecretKey: secretKey.trim(),
        supabaseUrl: state.backupConfig.supabaseUrl,
        supabaseAnonKey: state.backupConfig.supabaseAnonKey,
        supabaseBucket: state.backupConfig.supabaseBucket,
      ),
      error: null,
    );
  }

  Future<void> saveSupabaseConfig({
    required String url,
    required String anonKey,
    required String bucket,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('backup.supabase.url', url.trim());
    await prefs.setString('backup.supabase.anon_key', anonKey.trim());
    await prefs.setString('backup.supabase.bucket', bucket.trim());
    await prefs.setString(
      'backup_service_mode',
      BackupServiceMode.supabase.name,
    );
    state = state.copyWith(
      backupServiceMode: BackupServiceMode.supabase,
      backupConfig: BackupServiceConfig(
        webdavUrl: state.backupConfig.webdavUrl,
        webdavUsername: state.backupConfig.webdavUsername,
        webdavPassword: state.backupConfig.webdavPassword,
        webdavRemotePath: state.backupConfig.webdavRemotePath,
        s3Endpoint: state.backupConfig.s3Endpoint,
        s3Region: state.backupConfig.s3Region,
        s3Bucket: state.backupConfig.s3Bucket,
        s3AccessKey: state.backupConfig.s3AccessKey,
        s3SecretKey: state.backupConfig.s3SecretKey,
        supabaseUrl: url.trim(),
        supabaseAnonKey: anonKey.trim(),
        supabaseBucket: bucket.trim(),
      ),
      error: null,
    );
  }

  Future<void> setAutoSync(bool value) async {
    if (state.autoSync == value && !state.loading) return;
    ++_autoSyncRevision;
    final revision = _autoSyncRevision;
    state = state.copyWith(autoSync: value, error: null);
    if (!value) _resetAccountRecovery();
    if (value) _scheduleAccountRecovery(_ref.read(cloudAccountProvider));
    if (!value && _pull?.automatic == true) {
      _pull = null;
      state = state.copyWith(syncing: false);
    }
    final configuration = configureRealtime();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || revision != _autoSyncRevision) return;
    await prefs.setBool('auto_sync', value);
    await configuration;
  }

  Future<void> configureRealtime() async {
    if (state.autoSync &&
        (state.realtime.status == SyncRealtimeStatus.connecting ||
            state.realtime.status == SyncRealtimeStatus.connected)) {
      return;
    }
    final revision = ++_realtimeRevision;
    final session = _ref.read(sessionProvider);
    bool isCurrent() =>
        mounted &&
        revision == _realtimeRevision &&
        state.autoSync &&
        !state.realtime.isAuthenticationRejected &&
        identical(_ref.read(sessionProvider), session);
    if (!state.autoSync || session.loading || !session.isReal) {
      state = state.copyWith(realtime: _realtimeService.disconnect());
      return;
    }
    final account = _ref.read(cloudAccountProvider);
    if (account.status == CloudAccountStatus.expired ||
        account.status == CloudAccountStatus.forbidden) {
      accountStatusChanged(account);
      return;
    }
    if (!account.isConnected) return;
    try {
      final deviceId = await DeviceRegistrationService(
        apiClient: _ref.read(accountApiClientProvider),
        scope: _ref.read(accountStorageScopeProvider),
        isCurrentSession: isCurrent,
      ).ensureRegistered();
      if (!isCurrent()) return;
      final realtime = await _realtimeService.connect(
        enabled: state.autoSync,
        token: session.token,
        deviceId: deviceId,
      );
      if (!isCurrent()) return;
      state = state.copyWith(realtime: realtime, error: null);
    } catch (error) {
      if (!isCurrent()) return;
      _ref.read(cloudAccountProvider.notifier).reportFailure(error);
      state = state.copyWith(error: _syncErrorMessage(error));
    }
  }

  void sessionChanged() {
    _resetAccountRecovery();
    ++_realtimeRevision;
    ++_pushRevision;
    _pull = null;
    state = state.copyWith(
      realtime: _realtimeService.disconnect(),
      syncing: false,
      pushing: false,
      resetPull: true,
      resetPush: true,
      pendingLocalChanges: 0,
    );
    unawaited(load());
    // The account provider verifies the replacement session before connecting.
  }

  void accountStatusChanged(CloudAccountState account) {
    if (!mounted) return;
    if (account.isConnected) {
      _accountRecoveryTimer?.cancel();
      _accountRecoveryTimer = null;
      if (_recoverPending && state.autoSync && !state.loading) {
        _recoverPending = false;
        unawaited(_resumePendingAfterRecovery());
      } else if (state.autoSync &&
          !state.loading &&
          state.realtime.status == SyncRealtimeStatus.disconnected) {
        unawaited(configureRealtime());
      }
      return;
    }
    if (account.status == CloudAccountStatus.checking) return;
    if (account.status == CloudAccountStatus.unavailable && account.retryable) {
      _scheduleAccountRecovery(account);
      return;
    }
    _resetAccountRecovery();
    final statusCode = switch (account.status) {
      CloudAccountStatus.expired => 401,
      CloudAccountStatus.forbidden => 403,
      _ => null,
    };
    final session = _ref.read(sessionProvider);
    if (statusCode == null || session.loading || !session.isReal) {
      return;
    }
    ++_realtimeRevision;
    _pull = null;
    final realtime = state.realtime.authStatusCode == statusCode
        ? state.realtime
        : _realtimeService.rejectAccount(
            token: session.token!, statusCode: statusCode);
    state = state.copyWith(
      realtime: realtime,
      syncing: false,
      error: null,
    );
  }

  Future<void> simulateRealtimeEvent() async {
    _realtimeService.notifyRemoteChange();
    state = state.copyWith(realtime: _realtimeService.state, error: null);
  }

  Future<bool> testBackupConnection() async {
    final mode = state.backupServiceMode;
    if (!state.backupConfig.isConfigured(mode)) {
      state = state.copyWith(error: '请先配置 ${_backupModeLabel(mode)}');
      return false;
    }
    state = state.copyWith(testingBackup: true, error: null);
    try {
      await _cloudBackupService.testConnection(
        mode: mode,
        config: state.backupConfig,
      );
      state = state.copyWith(testingBackup: false, error: null);
      return true;
    } catch (error) {
      state = state.copyWith(
        testingBackup: false,
        error: _syncErrorMessage(error),
      );
      return false;
    }
  }

  Future<bool> uploadBackupSnapshot() async {
    final mode = state.backupServiceMode;
    if (!state.backupConfig.isConfigured(mode)) {
      state = state.copyWith(error: '请先配置 ${_backupModeLabel(mode)}');
      return false;
    }
    state = state.copyWith(uploadingBackup: true, error: null);
    try {
      final package = buildHayPetBackupPackage(_ref);
      await _cloudBackupService.uploadBackup(
        mode: mode,
        config: state.backupConfig,
        fileName: package.fileName,
        bytes: package.bytes,
        mimeType: package.mimeType,
      );
      state = state.copyWith(
        uploadingBackup: false,
        lastBackupAt: DateTime.now(),
        lastBackupFileName: package.fileName,
        error: null,
      );
      return true;
    } catch (error) {
      state = state.copyWith(
        uploadingBackup: false,
        error: _syncErrorMessage(error),
      );
      return false;
    }
  }

  bool _isCurrentPull(_SyncPullRun run) =>
      mounted &&
      identical(_pull, run) &&
      identical(_ref.read(sessionProvider), run.session) &&
      !state.realtime.isAuthenticationRejected &&
      (!run.automatic || state.autoSync);

  Future<bool> pullChanges({bool automatic = false}) {
    final session = _ref.read(sessionProvider);
    if (state.realtime.isAuthenticationRejected) return Future.value(false);
    if (automatic &&
        (!state.autoSync ||
            state.loading ||
            session.loading ||
            !session.isReal)) {
      return Future.value(false);
    }
    final current = _pull;
    if (current != null && _isCurrentPull(current)) {
      current.requested = true;
      return current.completed.future;
    }
    final run = _SyncPullRun(session, automatic);
    _pull = run;
    unawaited(_drainPull(run).then(run.completed.complete));
    return run.completed.future;
  }

  Future<bool> _drainPull(_SyncPullRun run) async {
    try {
      return await _performPull(run);
    } catch (error) {
      if (_isCurrentPull(run)) {
        if (error is ApiException &&
            (error.statusCode == 401 || error.statusCode == 403)) {
          _ref.read(cloudAccountProvider.notifier).reportFailure(error);
        } else {
          state = state.copyWith(error: _syncErrorMessage(error));
        }
      }
      return false;
    } finally {
      if (mounted && identical(_pull, run)) {
        _pull = null;
        state = state.copyWith(syncing: false, error: state.error);
      }
    }
  }

  Future<bool> _performPull(_SyncPullRun run) async {
    final dataMode = _ref.read(dataModeProvider);
    if (dataMode.isDemo) {
      state = state.copyWith(syncing: true, error: null);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!_isCurrentPull(run)) return false;
      state = state.copyWith(
        syncing: false,
        lastSyncAt: DateTime.now(),
        lastPulledChanges: 0,
        lastSyncHasMore: false,
        lastSyncCursor: state.lastSyncCursor ?? 0,
        error: null,
      );
      return true;
    }
    if (!dataMode.isReal || run.session.loading) {
      state = state.copyWith(error: '当前模式不连接后端同步服务');
      return false;
    }
    state = state.copyWith(syncing: true, error: null);
    final client = _ref.read(accountApiClientProvider);
    final applier = _ref.read(syncPullApplierProvider);
    await _ref
        .read(settingsProvider.notifier)
        .refreshRemote(isCurrentRun: () => _isCurrentPull(run));
    if (!_isCurrentPull(run)) return false;
    var pulled = 0;
    var applied = 0;
    var skipped = 0;
    // An explicit zero avoids the server's account-wide default cursor.
    var cursor = state.lastSyncCursor ?? 0;
    for (var page = 0; page < 100; page++) {
      if (!_isCurrentPull(run)) return false;
      run.requested = false;
      final data = await client.get('/sync/pull?cursor=$cursor');
      if (!_isCurrentPull(run)) return false;
      if (data is! Map<String, dynamic> ||
          data['changes'] is! List ||
          data['cursor'] is! int ||
          data['has_more'] is! bool) {
        throw const FormatException('同步响应格式无效，请重试');
      }
      final changes = data['changes'] as List;
      final nextCursor = data['cursor'] as int;
      final hasMore = data['has_more'] as bool;
      if (nextCursor < cursor ||
          ((hasMore || changes.isNotEmpty) && nextCursor <= cursor) ||
          (hasMore && changes.isEmpty) ||
          changes.any((change) => change is! Map<String, dynamic>)) {
        throw const FormatException('同步游标未有效前进，请重试');
      }
      // A cascade may commit during GET. Resolve deletion proof after the
      // page arrives, before any child tombstone can remove recovery context.
      if (!await _prepareRemotePetDeletions(() => _isCurrentPull(run),
          incomingChanges: changes.cast<Map<String, dynamic>>())) {
        return false;
      }
      // Apply before publishing UI updates or committing this page's cursor.
      // Unsupported operations are legitimate skips. Known native entities must
      // apply successfully (including idempotent deletes) before acknowledgement.
      final applySummary =
          changes.isEmpty ? null : await applier.applyChanges(changes);
      if (!_isCurrentPull(run)) return false;
      final nativeChanges = changes
          .whereType<Map<String, dynamic>>()
          .where(_requiresNativeApply)
          .length;
      if (!kIsWeb &&
          applySummary != null &&
          (applySummary.applied < nativeChanges ||
              applySummary.applied + applySummary.skipped != changes.length)) {
        throw StateError('部分同步变更未写入本地缓存，请重试');
      }
      final activePetId = _ref.read(petStateProvider).activePet?.id;
      final refreshPets = changes.whereType<Map<String, dynamic>>().any(
            (change) =>
                change['entity_type'] == 'pet' ||
                (activePetId != null &&
                    change['action'] == 'delete' &&
                    const {'weight', 'expense', 'event', 'photo'}
                        .contains(change['entity_type']) &&
                    change['data'] is Map &&
                    change['data']['pet_id'] == activePetId),
          );
      if (refreshPets) {
        // Child tombstones can occupy a whole page before the parent marker.
        // Resolve the active pet before requesting records for a deleted owner.
        final pets = _ref.read(petStateProvider.notifier);
        await pets.loadPets();
        if (!_isCurrentPull(run)) return false;
        final currentPets = _ref.read(petStateProvider);
        if (!identical(_ref.read(petStateProvider.notifier), pets) ||
            currentPets.loading ||
            currentPets.error != null) {
          throw StateError(currentPets.error ?? '宠物档案尚未刷新，请重试');
        }
      }
      if (changes.whereType<Map<String, dynamic>>().any(
            (change) => change['entity_type'] == 'settings',
          )) {
        await _ref.read(settingsProvider.notifier).load();
        if (!_isCurrentPull(run)) return false;
      }
      if (changes.whereType<Map<String, dynamic>>().any(
            (change) => change['entity_type'] == 'user_tag',
          )) {
        _ref.invalidate(userTagsProvider);
      }
      if (changes.whereType<Map<String, dynamic>>().any(_affectsPhotos) ||
          (refreshPets &&
              _ref.read(petStateProvider).activePet?.id != activePetId)) {
        final sourcesCurrent = await _refreshPhotoRecordSources(run, changes);
        if (!_isCurrentPull(run)) return false;
        if (!sourcesCurrent) continue;
        final petId = _ref.read(petStateProvider).activePet?.id;
        final photos = _ref.read(photoStateProvider.notifier);
        final refresh = photos.load(petId, forceRefresh: true);
        if (_ref.exists(recordAttachmentPhotosProvider)) {
          photos.mergeRecordAttachments(
              _ref.read(recordAttachmentPhotosProvider));
        }
        await refresh;
        if (!_isCurrentPull(run)) return false;
        if (_ref.read(petStateProvider).activePet?.id != petId ||
            !identical(_ref.read(photoStateProvider.notifier), photos)) {
          continue;
        }
        if (_ref.read(photoStateProvider).error != null) {
          throw StateError(_ref.read(photoStateProvider).error!);
        }
      }
      if (!_isCurrentPull(run)) return false;
      pulled += changes.length;
      applied += applySummary?.applied ?? 0;
      skipped += applySummary?.skipped ?? 0;
      cursor = nextCursor;
      state = state.copyWith(
        lastSyncAt: DateTime.now(),
        lastPulledChanges: pulled,
        lastAppliedChanges: applied,
        lastApplySkipped: skipped,
        lastSyncHasMore: hasMore,
        lastSyncCursor: cursor,
        error: null,
      );
      if (!hasMore && !run.requested) return true;
    }
    state = state.copyWith(lastSyncHasMore: true);
    throw StateError('同步变更过多，请继续同步剩余变更');
  }

  Future<bool> _refreshPhotoRecordSources(
    _SyncPullRun run,
    List<dynamic> changes,
  ) {
    final types = changes
        .whereType<Map<String, dynamic>>()
        .where(_affectsPhotos)
        .map((change) => change['entity_type'] as String)
        .toSet();
    return _refreshRecordSources(() => _isCurrentPull(run), types);
  }

  Future<bool> _refreshRecordSources(
    bool Function() isCurrentRun,
    Set<String> types,
  ) async {
    if (!isCurrentRun()) return false;
    final petId = _ref.read(petStateProvider).activePet?.id;
    bool isCurrent() =>
        isCurrentRun() && _ref.read(petStateProvider).activePet?.id == petId;
    // Refresh existing record projections as well as canonical photo rows.
    // Recreating their notifiers would briefly empty an open attachment preview.
    for (final type in types) {
      if (!isCurrent()) return false;
      String? error;
      if (type == 'weight' && _ref.exists(weightStateProvider)) {
        final notifier = _ref.read(weightStateProvider.notifier);
        await notifier.loadWeights();
        if (!isCurrent()) return false;
        if (!identical(_ref.read(weightStateProvider.notifier), notifier)) {
          return false;
        }
        error = _ref.read(weightStateProvider).error;
      } else if (type == 'expense' && _ref.exists(expenseStateProvider)) {
        final notifier = _ref.read(expenseStateProvider.notifier);
        await notifier.loadExpenses();
        if (!isCurrent()) return false;
        if (!identical(_ref.read(expenseStateProvider.notifier), notifier)) {
          return false;
        }
        error = _ref.read(expenseStateProvider).error;
      } else if (type == 'event' && _ref.exists(eventStateProvider)) {
        final notifier = _ref.read(eventStateProvider.notifier);
        await notifier.loadEvents();
        if (!isCurrent()) return false;
        if (!identical(_ref.read(eventStateProvider.notifier), notifier)) {
          return false;
        }
        error = _ref.read(eventStateProvider).error;
      }
      if (error != null) throw StateError(error);
    }
    return isCurrent();
  }

  Future<bool> _prepareRemotePetDeletions(bool Function() isCurrentRun,
      {List<Map<String, dynamic>> incomingChanges = const []}) async {
    if (!isCurrentRun()) return false;
    final recovery = _ref.read(remotePetDeletionRecoveryProvider);
    final preserved = await recovery.prepare(incomingChanges: incomingChanges);
    if (!isCurrentRun()) return false;
    final activePetId = _ref.read(petStateProvider).activePet?.id;
    final suppressed =
        activePetId != null && await recovery.isSuppressed(activePetId);
    if (!isCurrentRun()) return false;
    if (preserved > 0 || suppressed) {
      if (!await _refreshPetSources(isCurrentRun)) return false;
      if (!isCurrentRun()) return false;
      final pending = await _ref.read(syncChangeStoreProvider).countPending();
      if (!isCurrentRun()) return false;
      state = state.copyWith(pendingLocalChanges: pending);
    }
    return isCurrentRun();
  }

  Future<void> refreshAfterPetRecovery() async {
    final session = _ref.read(sessionProvider);
    bool isCurrent() =>
        mounted && identical(_ref.read(sessionProvider), session);
    if (!await _refreshPetSources(isCurrent)) return;
    final pending = await _ref.read(syncChangeStoreProvider).countPending();
    if (isCurrent()) state = state.copyWith(pendingLocalChanges: pending);
  }

  Future<bool> _refreshPetSources(bool Function() isCurrentRun) async {
    if (!isCurrentRun()) return false;
    final pets = _ref.read(petStateProvider.notifier);
    await pets.loadPets();
    if (!isCurrentRun()) return false;
    final currentPets = _ref.read(petStateProvider);
    if (!identical(_ref.read(petStateProvider.notifier), pets) ||
        currentPets.loading ||
        currentPets.error != null) {
      throw StateError(currentPets.error ?? '宠物档案尚未刷新，请重试');
    }
    final petId = currentPets.activePet?.id;
    bool isCurrent() =>
        isCurrentRun() && _ref.read(petStateProvider).activePet?.id == petId;
    // Reconcile projections after local compensation or remote preservation.
    if (!await _refreshRecordSources(
        isCurrent, const {'weight', 'expense', 'event'})) {
      return false;
    }
    if (!isCurrent()) return false;
    if (_ref.exists(photoStateProvider)) {
      final photos = _ref.read(photoStateProvider.notifier);
      final refresh = photos.load(petId, forceRefresh: true);
      if (_ref.exists(recordAttachmentPhotosProvider)) {
        photos
            .mergeRecordAttachments(_ref.read(recordAttachmentPhotosProvider));
      }
      await refresh;
      if (!isCurrent() ||
          !identical(_ref.read(photoStateProvider.notifier), photos)) {
        return false;
      }
      final error = _ref.read(photoStateProvider).error;
      if (error != null) throw StateError(error);
    }
    return isCurrent();
  }

  /// True means the request cycle completed, not that every row was uploaded.
  /// Callers must also inspect pending counts and per-item results.
  Future<bool> pushChanges({bool automatic = false}) async {
    if (state.pushing || (automatic && !state.autoSync)) return false;
    final session = _ref.read(sessionProvider);
    final revision = ++_pushRevision;
    bool isCurrent() =>
        mounted &&
        revision == _pushRevision &&
        identical(_ref.read(sessionProvider), session);
    final dataMode = _ref.read(dataModeProvider);
    if (dataMode.isDemo) {
      state = state.copyWith(pushing: true, error: null);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!isCurrent()) return false;
      state = state.copyWith(
        pushing: false,
        pendingLocalChanges: 0,
        lastPushAt: DateTime.now(),
        lastPushAccepted: 0,
        lastPushRejected: 0,
        lastPushSkipped: 0,
        lastPushResults: const [],
        error: null,
      );
      return true;
    }
    if (!dataMode.isReal || session.loading) {
      state = state.copyWith(error: '当前模式不连接后端同步服务');
      return false;
    }
    state = state.copyWith(pushing: true, error: null);
    final store = _ref.read(syncChangeStoreProvider);
    try {
      if (!await _prepareRemotePetDeletions(isCurrent)) {
        if (isCurrent()) throw StateError('当前宠物已变更，请重试同步');
        return false;
      }
      final summary = await SyncEngine(
        apiClient: _ref.read(accountApiClientProvider),
        store: store,
        isCurrentSession: isCurrent,
      ).pushPending();
      if (!isCurrent()) return false;
      if (summary.results
          .any((result) => result.entityType == 'pet' && result.isRejected)) {
        final refreshed = await _refreshPetSources(isCurrent);
        if (!isCurrent()) return false;
        if (!refreshed) throw StateError('当前宠物已变更，请重试刷新');
      }
      final pendingLocalChanges = await store.countPending();
      if (!isCurrent()) return false;
      state = state.copyWith(
        pushing: false,
        pendingLocalChanges: pendingLocalChanges,
        lastPushAt: DateTime.now(),
        lastPushAccepted: summary.accepted,
        lastPushRejected: summary.rejected,
        lastPushSkipped: summary.skipped,
        lastPushResults: summary.results,
        error: null,
      );
      return true;
    } catch (error) {
      if (!isCurrent()) return false;
      if ((error is ApiException &&
              (error.statusCode == 401 || error.statusCode == 403)) ||
          (automatic && state.autoSync && isRetryableCloudFailure(error))) {
        _ref.read(cloudAccountProvider.notifier).reportFailure(error);
      }
      state = state.copyWith(pushing: false, error: _syncErrorMessage(error));
      return false;
    }
  }

  Future<bool> syncNow() async {
    final session = _ref.read(sessionProvider);
    final pushed = await pushChanges();
    if (!pushed ||
        !mounted ||
        !identical(_ref.read(sessionProvider), session)) {
      return false;
    }
    return pullChanges();
  }

  Future<void> refreshBackups() async {
    final dataMode = _ref.read(dataModeProvider);
    if (dataMode.isDemo) {
      final now = DateTime.now();
      state = state.copyWith(
        loading: false,
        backups: [
          BackupRunSummary(
            id: 'demo-backup-1',
            status: 'completed',
            fileSize: 1024 * 1024 * 2,
            startedAt: now.subtract(const Duration(days: 1, seconds: 8)),
            completedAt: now.subtract(const Duration(days: 1)),
          ),
          BackupRunSummary(
            id: 'demo-backup-2',
            status: 'completed',
            fileSize: 1024 * 768,
            startedAt: now.subtract(const Duration(days: 7, seconds: 6)),
            completedAt: now.subtract(const Duration(days: 7)),
          ),
        ],
        error: null,
      );
      return;
    }
    if (!dataMode.isReal) {
      state = state.copyWith(loading: false, backups: const [], error: null);
      return;
    }
    try {
      final data = await apiClient.get('/admin/backup/runs');
      final backups = data is List
          ? data
              .whereType<Map<String, dynamic>>()
              .map(BackupRunSummary.fromJson)
              .toList()
          : <BackupRunSummary>[];
      state = state.copyWith(loading: false, backups: backups, error: null);
    } catch (error) {
      state = state.copyWith(
        loading: false,
        error: _syncErrorMessage(error),
      );
    }
  }

  Future<bool> runBackup() async {
    final dataMode = _ref.read(dataModeProvider);
    if (dataMode.isDemo) {
      state = state.copyWith(runningBackup: true, error: null);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      final now = DateTime.now();
      state = state.copyWith(
        runningBackup: false,
        backups: [
          BackupRunSummary(
            id: 'demo-backup-${now.millisecondsSinceEpoch}',
            status: 'completed',
            fileSize: 1024 * 1024 * 3,
            startedAt: now.subtract(const Duration(seconds: 4)),
            completedAt: now,
          ),
          ...state.backups,
        ],
        error: null,
      );
      return true;
    }
    if (!dataMode.isReal) {
      state = state.copyWith(error: '当前模式不连接后端备份服务');
      return false;
    }
    state = state.copyWith(runningBackup: true, error: null);
    try {
      await apiClient.post(
        '/admin/backup/run',
        body: {
          'include_attachments': true,
          'encrypt': false,
          'push_remotes': false,
        },
      );
      state = state.copyWith(runningBackup: false, error: null);
      await refreshBackups();
      return true;
    } catch (error) {
      state = state.copyWith(
        runningBackup: false,
        error: _syncErrorMessage(error),
      );
      return false;
    }
  }
}

final syncBackupProvider =
    StateNotifierProvider<SyncBackupNotifier, SyncBackupState>((ref) {
  ref.watch(accountApiClientProvider.select((client) => client.baseUrl));
  final notifier = SyncBackupNotifier(ref);
  ref.listen(sessionProvider, (previous, next) {
    if (!identical(previous, next)) notifier.sessionChanged();
  });
  ref.listen(cloudAccountProvider, (_, next) {
    notifier.accountStatusChanged(next);
  });
  return notifier;
});

/// Retry timing is independent of UI and injectable for deterministic tests.
final syncAccountRecoveryDelayProvider =
    Provider<Duration Function(int)>((ref) {
  return (attempt) =>
      Duration(seconds: [2, 5, 10, 20, 30][attempt.clamp(0, 4)]);
});

final syncRealtimeChannelFactoryProvider =
    Provider<WebSocketChannel Function(Uri)>((ref) => WebSocketChannel.connect);

final syncPullApplierProvider =
    Provider<SyncPullApplier>(createSyncPullApplier);

class _SyncPullRun {
  _SyncPullRun(this.session, this.automatic);

  final SessionState session;
  final bool automatic;
  final completed = Completer<bool>();
  bool requested = false;
}

bool _requiresNativeApply(Map<String, dynamic> change) {
  const entities = {
    'pet',
    'weight',
    'expense',
    'event',
    'photo',
    'user_tag',
    'settings'
  };
  if (change['entity_type'] == 'settings') {
    final id = change['entity_id'];
    if (id is! String) return true;
    if (change['action'] == 'delete') {
      return settingsDefaults.containsKey(id) || id == 'media';
    }
    final data = change['data'];
    if (data == null) return false;
    return data is! Map<String, dynamic> ||
        scopedSettingsLeaves(id, change['action']?.toString() ?? '', data,
                SettingsFieldMetadata())
            .isNotEmpty;
  }
  return entities.contains(change['entity_type']);
}

bool _affectsPhotos(Map<String, dynamic> change) {
  if (change['entity_type'] == 'photo') return true;
  if (!const {'weight', 'expense', 'event'}.contains(change['entity_type'])) {
    return false;
  }
  final data = change['data'];
  // Deletes and partial updates may remove an attachment without including it.
  return change['action'] != 'create' ||
      (data is Map<String, dynamic> && data.containsKey('images'));
}

SyncServiceMode _modeFromValue(String? value) {
  return SyncServiceMode.values.firstWhere(
    (mode) => mode.name == value,
    orElse: () => SyncServiceMode.local,
  );
}

BackupServiceMode _backupModeFromValue(String? value) {
  return BackupServiceMode.values.firstWhere(
    (mode) => mode.name == value,
    orElse: () => BackupServiceMode.webdav,
  );
}

String _maskEndpoint(String value) {
  final trimmed = value.trim();
  if (trimmed.length <= 28) return trimmed;
  return '${trimmed.substring(0, 18)}...${trimmed.substring(trimmed.length - 7)}';
}

String _backupModeLabel(BackupServiceMode mode) {
  return switch (mode) {
    BackupServiceMode.webdav => 'WebDAV',
    BackupServiceMode.s3 => 'S3',
    BackupServiceMode.supabase => 'Supabase',
  };
}

String _syncErrorMessage(Object error) {
  return userFacingError(error, fallback: '同步操作失败，请稍后重试');
}
