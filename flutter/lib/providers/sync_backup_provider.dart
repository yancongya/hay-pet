import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import '../models/sync_change.dart';
import '../services/cloud_backup_service.dart';
import '../services/device_registration_service.dart';
import '../services/sync_change_store.dart';
import '../services/sync_engine.dart';
import '../services/sync_pull_applier.dart';
import 'user_tag_providers.dart';
import '../services/sync_realtime_service.dart';
import '../utils/backup_export_package.dart';
import '../utils/user_facing_error.dart';
import 'data_mode_provider.dart';
import 'session_providers.dart';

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
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      lastBackupFileName: lastBackupFileName ?? this.lastBackupFileName,
      lastPulledChanges: lastPulledChanges ?? this.lastPulledChanges,
      lastAppliedChanges: lastAppliedChanges ?? this.lastAppliedChanges,
      lastApplySkipped: lastApplySkipped ?? this.lastApplySkipped,
      lastSyncHasMore: lastSyncHasMore ?? this.lastSyncHasMore,
      lastSyncCursor: lastSyncCursor ?? this.lastSyncCursor,
      pendingLocalChanges: pendingLocalChanges ?? this.pendingLocalChanges,
      lastPushAt: lastPushAt ?? this.lastPushAt,
      lastPushAccepted: lastPushAccepted ?? this.lastPushAccepted,
      lastPushRejected: lastPushRejected ?? this.lastPushRejected,
      lastPushSkipped: lastPushSkipped ?? this.lastPushSkipped,
      lastPushResults: lastPushResults ?? this.lastPushResults,
      realtime: realtime ?? this.realtime,
      backups: backups ?? this.backups,
    );
  }
}

class SyncBackupNotifier extends StateNotifier<SyncBackupState> {
  SyncBackupNotifier(this._ref) : super(const SyncBackupState()) {
    load();
  }

  final Ref _ref;
  final CloudBackupService _cloudBackupService = const CloudBackupService();
  final SyncChangeStore _syncChangeStore = const SyncChangeStore();
  final DeviceRegistrationService _deviceRegistrationService =
      DeviceRegistrationService();
  late final SyncRealtimeService _realtimeService = SyncRealtimeService(
    onRemoteChange: () async {
      await pullChanges();
    },
  );

  @override
  void dispose() {
    _realtimeService.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final autoSync = prefs.getBool('auto_sync') ?? false;
    final pendingLocalChanges = await _syncChangeStore.countPending();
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
      autoSync: autoSync,
      pendingLocalChanges: pendingLocalChanges,
      loading: false,
      error: null,
    );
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
    if (state.autoSync == value) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_sync', value);
    state = state.copyWith(autoSync: value, error: null);
    await configureRealtime();
  }

  Future<void> configureRealtime() async {
    final dataMode = _ref.read(dataModeProvider);
    final session = _ref.read(sessionProvider);
    final deviceId = dataMode.isReal
        ? await _deviceRegistrationService.ensureRegistered()
        : null;
    final realtime = await _realtimeService.connect(
      enabled: state.autoSync && dataMode.isReal,
      token: session.token,
      deviceId: deviceId,
    );
    state = state.copyWith(realtime: realtime, error: null);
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

  Future<bool> pullChanges() async {
    final dataMode = _ref.read(dataModeProvider);
    if (dataMode.isDemo) {
      state = state.copyWith(syncing: true, error: null);
      await Future<void>.delayed(const Duration(milliseconds: 700));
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
    if (!dataMode.isReal) {
      state = state.copyWith(error: '当前模式不连接后端同步服务');
      return false;
    }
    state = state.copyWith(syncing: true, error: null);
    try {
      final path = state.lastSyncCursor == null
          ? '/sync/pull'
          : '/sync/pull?cursor=${state.lastSyncCursor}';
      final data = await apiClient.get(path);
      final changes = data is Map<String, dynamic> && data['changes'] is List
          ? data['changes'] as List
          : const [];
      final applySummary = await const SyncPullApplier().applyChanges(changes);
      if (changes.whereType<Map<String, dynamic>>().any(
            (change) => change['entity_type'] == 'user_tag',
          )) {
        _ref.invalidate(userTagsProvider);
      }
      state = state.copyWith(
        syncing: false,
        lastSyncAt: DateTime.now(),
        lastPulledChanges: changes.length,
        lastAppliedChanges: applySummary.applied,
        lastApplySkipped: applySummary.skipped,
        lastSyncHasMore:
            data is Map<String, dynamic> ? data['has_more'] == true : false,
        lastSyncCursor: data is Map<String, dynamic>
            ? (data['cursor'] as num?)?.toInt()
            : state.lastSyncCursor,
        error: null,
      );
      return true;
    } catch (error) {
      state = state.copyWith(syncing: false, error: _syncErrorMessage(error));
      return false;
    }
  }

  Future<bool> pushChanges() async {
    final dataMode = _ref.read(dataModeProvider);
    if (dataMode.isDemo) {
      state = state.copyWith(pushing: true, error: null);
      await Future<void>.delayed(const Duration(milliseconds: 500));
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
    if (!dataMode.isReal) {
      state = state.copyWith(error: '当前模式不连接后端同步服务');
      return false;
    }
    state = state.copyWith(pushing: true, error: null);
    try {
      final summary = await SyncEngine(
        apiClient: apiClient,
        store: _syncChangeStore,
      ).pushPending();
      final pendingLocalChanges = await _syncChangeStore.countPending();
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
      state = state.copyWith(pushing: false, error: _syncErrorMessage(error));
      return false;
    }
  }

  Future<bool> syncNow() async {
    final pushed = await pushChanges();
    if (!pushed) return false;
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
  return SyncBackupNotifier(ref);
});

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
