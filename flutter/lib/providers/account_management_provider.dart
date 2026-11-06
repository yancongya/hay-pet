import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/storage_stats.dart';

import '../api/client.dart';
import '../services/account_storage_scope.dart';
import '../services/device_registration_service.dart';
import '../utils/user_facing_error.dart';
import 'account_storage_providers.dart';
import 'session_providers.dart';

enum DeviceViewMode {
  deduped,
  sessions;

  String get queryValue => name;

  String get label => switch (this) {
        DeviceViewMode.deduped => '去重设备',
        DeviceViewMode.sessions => '全部会话',
      };
}

class ManagedDevice {
  const ManagedDevice({
    required this.id,
    required this.name,
    required this.platform,
    this.appVersion,
    this.osVersion,
    this.deviceModel,
    this.lastIp,
    this.lastSeenAt,
    this.createdAt,
    this.isOnline = false,
  });

  final String id;
  final String name;
  final String platform;
  final String? appVersion;
  final String? osVersion;
  final String? deviceModel;
  final String? lastIp;
  final DateTime? lastSeenAt;
  final DateTime? createdAt;
  final bool isOnline;

  factory ManagedDevice.fromJson(Map<String, dynamic> json) {
    return ManagedDevice(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '未知设备',
      platform: json['platform']?.toString() ?? 'unknown',
      appVersion: json['app_version']?.toString(),
      osVersion: json['os_version']?.toString(),
      deviceModel: json['device_model']?.toString(),
      lastIp: json['last_ip']?.toString(),
      lastSeenAt: DateTime.tryParse(json['last_seen_at']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      isOnline: json['is_online'] == true,
    );
  }
}

class DeviceManagementState {
  const DeviceManagementState({
    this.loading = true,
    this.heartbeating = false,
    this.revokingId,
    this.error,
    this.devices = const [],
    this.total = 0,
    this.onlineCount = 0,
    this.viewMode = DeviceViewMode.deduped,
    this.currentDeviceId,
    this.lastHeartbeatAt,
  });

  final bool loading;
  final bool heartbeating;
  final String? revokingId;
  final String? error;
  final List<ManagedDevice> devices;
  final int total;
  final int onlineCount;
  final DeviceViewMode viewMode;
  final String? currentDeviceId;
  final DateTime? lastHeartbeatAt;

  DeviceManagementState copyWith({
    bool? loading,
    bool? heartbeating,
    String? revokingId,
    String? error,
    List<ManagedDevice>? devices,
    int? total,
    int? onlineCount,
    DeviceViewMode? viewMode,
    String? currentDeviceId,
    DateTime? lastHeartbeatAt,
  }) {
    return DeviceManagementState(
      loading: loading ?? this.loading,
      heartbeating: heartbeating ?? this.heartbeating,
      revokingId: revokingId,
      error: error,
      devices: devices ?? this.devices,
      total: total ?? this.total,
      onlineCount: onlineCount ?? this.onlineCount,
      viewMode: viewMode ?? this.viewMode,
      currentDeviceId: currentDeviceId ?? this.currentDeviceId,
      lastHeartbeatAt: lastHeartbeatAt ?? this.lastHeartbeatAt,
    );
  }
}

class DeviceManagementNotifier extends StateNotifier<DeviceManagementState> {
  DeviceManagementNotifier(Ref ref)
      : _session = ref.watch(sessionProvider),
        _apiClient = ref.watch(accountApiClientProvider),
        _scope = ref.watch(accountStorageScopeProvider),
        super(const DeviceManagementState()) {
    var active = true;
    ref.onDispose(() => active = false);
    _isCurrentSession = () =>
        active &&
        mounted &&
        identical(ref.read(sessionProvider), _session) &&
        identical(ref.read(accountApiClientProvider), _apiClient) &&
        identical(ref.read(accountStorageScopeProvider), _scope);
    _deviceRegistrationService = DeviceRegistrationService(
      scope: _scope,
      apiClient: _apiClient,
      isCurrentSession: _isCurrentSession,
    );
    refresh();
  }

  final SessionState _session;
  final ApiClient _apiClient;
  final AccountStorageScope _scope;
  late final bool Function() _isCurrentSession;
  late final DeviceRegistrationService _deviceRegistrationService;

  Future<void> refresh() async {
    if (!_isCurrentSession()) return;
    if (!_session.isReal || !_scope.isAccount || !_scope.isUsable) {
      state = const DeviceManagementState(loading: false);
      return;
    }
    state = state.copyWith(loading: true, error: null);
    try {
      final deviceId = await _deviceRegistrationService.ensureRegistered();
      if (!_isCurrentSession()) return;
      if (deviceId != null && deviceId.isNotEmpty) {
        state = state.copyWith(currentDeviceId: deviceId);
        final ok = await _heartbeatCurrentDevice(updateLoading: false);
        if (!_isCurrentSession()) return;
        if (!ok) {
          state = state.copyWith(loading: false, error: state.error);
          return;
        }
      }
      final data = await _apiClient.get(
        '/devices?view=${state.viewMode.queryValue}&active_within_days=30',
      );
      if (!_isCurrentSession()) return;
      final items = data is Map<String, dynamic> && data['items'] is List
          ? (data['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ManagedDevice.fromJson)
              .toList()
          : <ManagedDevice>[];
      state = state.copyWith(
        loading: false,
        devices: items,
        total: data is Map<String, dynamic>
            ? (data['total'] as num?)?.toInt() ?? items.length
            : items.length,
        onlineCount: data is Map<String, dynamic>
            ? (data['online_count'] as num?)?.toInt() ??
                items.where((device) => device.isOnline).length
            : items.where((device) => device.isOnline).length,
        error: null,
      );
    } catch (error) {
      if (!_isCurrentSession()) return;
      state = state.copyWith(
        loading: false,
        error: userFacingError(error, fallback: '设备列表加载失败，请稍后重试'),
      );
    }
  }

  Future<void> setViewMode(DeviceViewMode viewMode) async {
    if (!_isCurrentSession()) return;
    if (state.viewMode == viewMode) return;
    state = state.copyWith(viewMode: viewMode);
    await refresh();
  }

  Future<bool> heartbeatCurrentDevice() {
    return _heartbeatCurrentDevice();
  }

  Future<bool> _heartbeatCurrentDevice({bool updateLoading = true}) async {
    if (!_isCurrentSession() ||
        !_session.isReal ||
        !_scope.isAccount ||
        !_scope.isUsable) {
      return false;
    }

    if (updateLoading) {
      state = state.copyWith(heartbeating: true, error: null);
    }
    try {
      final ok = await _deviceRegistrationService.heartbeat(
        deviceId: state.currentDeviceId,
      );
      if (!_isCurrentSession()) return false;
      final deviceId = await _deviceRegistrationService.getCurrentDeviceId();
      if (!_isCurrentSession()) return false;
      state = state.copyWith(
        heartbeating: false,
        currentDeviceId: deviceId,
        lastHeartbeatAt: ok ? DateTime.now() : state.lastHeartbeatAt,
        error: null,
      );
      return ok;
    } catch (error) {
      if (!_isCurrentSession()) return false;
      state = state.copyWith(
        heartbeating: false,
        error: userFacingError(error, fallback: '设备状态更新失败，请稍后重试'),
      );
      return false;
    }
  }

  Future<bool> revoke(String id) async {
    if (!_isCurrentSession() ||
        !_session.isReal ||
        !_scope.isAccount ||
        !_scope.isUsable) {
      return false;
    }
    state = state.copyWith(revokingId: id, error: null);
    try {
      await _apiClient.post('/devices/$id/revoke');
      if (!_isCurrentSession()) return false;
      state = state.copyWith(
        revokingId: null,
        devices: state.devices.where((device) => device.id != id).toList(),
        total: state.total > 0 ? state.total - 1 : 0,
        onlineCount: state.devices
            .where((device) => device.id != id && device.isOnline)
            .length,
        error: null,
      );
      return true;
    } catch (error) {
      if (!_isCurrentSession()) return false;
      state = state.copyWith(
        revokingId: null,
        error: userFacingError(error, fallback: '撤销设备失败，请稍后重试'),
      );
      return false;
    }
  }
}

class ManagedMember {
  const ManagedMember({
    required this.id,
    required this.username,
    required this.email,
    required this.isAdmin,
    required this.isEnabled,
    required this.createdAt,
  });

  final String id;
  final String username;
  final String email;
  final bool isAdmin;
  final bool isEnabled;
  final DateTime? createdAt;

  factory ManagedMember.fromJson(Map<String, dynamic> json) {
    return ManagedMember(
      id: json['id']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      isAdmin: json['is_admin'] == true,
      isEnabled: json['is_enabled'] != false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class MemberManagementState {
  const MemberManagementState({
    this.loading = true,
    this.permissionDenied = false,
    this.mutatingId,
    this.error,
    this.members = const [],
    this.storageByUser = const {},
  });

  final bool loading;
  final bool permissionDenied;
  final String? mutatingId;
  final String? error;
  final List<ManagedMember> members;
  final Map<String, AccountStorageStats> storageByUser;

  int get adminCount => members.where((member) => member.isAdmin).length;
  int get enabledCount => members.where((member) => member.isEnabled).length;

  MemberManagementState copyWith({
    bool? loading,
    bool? permissionDenied,
    String? mutatingId,
    String? error,
    List<ManagedMember>? members,
    Map<String, AccountStorageStats>? storageByUser,
  }) {
    return MemberManagementState(
      loading: loading ?? this.loading,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      mutatingId: mutatingId,
      error: error,
      members: members ?? this.members,
      storageByUser: storageByUser ?? this.storageByUser,
    );
  }
}

class MemberDraft {
  const MemberDraft({
    required this.username,
    required this.email,
    required this.password,
    required this.isAdmin,
  });

  final String username;
  final String email;
  final String password;
  final bool isAdmin;
}

class MemberManagementNotifier extends StateNotifier<MemberManagementState> {
  MemberManagementNotifier(Ref ref)
      : _session = ref.watch(sessionProvider),
        _apiClient = ref.watch(accountApiClientProvider),
        super(const MemberManagementState()) {
    var active = true;
    ref.onDispose(() => active = false);
    _isCurrentSession = () =>
        active &&
        mounted &&
        identical(ref.read(sessionProvider), _session) &&
        identical(ref.read(accountApiClientProvider), _apiClient);
    refresh();
  }

  final SessionState _session;
  final ApiClient _apiClient;
  late final bool Function() _isCurrentSession;
  int _storageRefreshRevision = 0;

  Future<void> refresh() async {
    if (!_isCurrentSession()) return;
    final revision = ++_storageRefreshRevision;
    bool isCurrentRequest() =>
        _isCurrentSession() && revision == _storageRefreshRevision;
    if (!_session.isReal) {
      state = const MemberManagementState(loading: false);
      return;
    }
    state = state.copyWith(loading: true, error: null);
    try {
      final responses = await Future.wait([
        _apiClient.get('/auth/members'),
        _loadStoragePages(isCurrentRequest),
      ]);
      if (!isCurrentRequest()) return;
      final data = responses[0];
      final members = data is List
          ? data
              .whereType<Map<String, dynamic>>()
              .map(ManagedMember.fromJson)
              .toList()
          : <ManagedMember>[];
      final storage = responses[1] as Map<String, AccountStorageStats>;
      state = state.copyWith(
        loading: false,
        permissionDenied: false,
        members: members,
        storageByUser: storage,
        error: null,
      );
    } catch (error) {
      if (!isCurrentRequest()) return;
      state = state.copyWith(
        loading: false,
        permissionDenied: error is ApiException && error.statusCode == 403,
        error: userFacingError(error, fallback: '成员列表加载失败，请稍后重试'),
      );
    }
  }

  Future<Map<String, AccountStorageStats>> _loadStoragePages(
      bool Function() isCurrentRequest) async {
    const pageSize = 100;
    const maxPages = 100;
    final storage = <String, AccountStorageStats>{};
    int? expectedTotal;
    for (var page = 1; page <= maxPages; page++) {
      if (!isCurrentRequest()) return {};
      final data = await _apiClient
          .get('/admin/storage/accounts?page=$page&page_size=$pageSize');
      if (!isCurrentRequest()) return {};
      if (data is! Map<String, dynamic> || data['items'] is! List) {
        throw const FormatException('Invalid storage page');
      }
      final items = data['items'] as List;
      final total = data['total'];
      if ((data['page'] != null && data['page'] != page) ||
          (data['page_size'] != null && data['page_size'] != pageSize) ||
          items.length > pageSize ||
          (total != null &&
              (total is! int || total < 0 || total > pageSize * maxPages)) ||
          (expectedTotal != null && total != expectedTotal)) {
        throw const FormatException('Inconsistent storage pagination');
      }
      expectedTotal ??= total as int?;
      for (final item in items) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid storage account');
        }
        final stats = AccountStorageStats.fromJson(item);
        final id = stats.userId;
        if (id == null || id.isEmpty || storage.containsKey(id)) {
          throw const FormatException('Duplicate or missing storage account');
        }
        storage[id] = stats;
      }
      if (expectedTotal != null) {
        if (storage.length > expectedTotal ||
            (items.length < pageSize && storage.length != expectedTotal)) {
          throw const FormatException('Incomplete storage pagination');
        }
        if (storage.length == expectedTotal) return storage;
      } else if (items.length < pageSize) {
        return storage;
      }
    }
    throw const FormatException('Storage pagination limit exceeded');
  }

  Future<bool> create(MemberDraft draft) async {
    if (!_isCurrentSession() || !_session.isReal) return false;
    state = state.copyWith(mutatingId: 'create', error: null);
    try {
      await _apiClient.post(
        '/auth/members',
        body: {
          'username': draft.username,
          'email': draft.email,
          'password': draft.password,
          'is_admin': draft.isAdmin,
        },
      );
      if (!_isCurrentSession()) return false;
      state = state.copyWith(mutatingId: null, error: null);
      await refresh();
      if (!_isCurrentSession()) return false;
      return state.error == null;
    } catch (error) {
      if (!_isCurrentSession()) return false;
      state = state.copyWith(
        mutatingId: null,
        error: userFacingError(error, fallback: '创建成员失败，请稍后重试'),
      );
      return false;
    }
  }

  Future<bool> updateRole(ManagedMember member, bool isAdmin) {
    return _patch(member.id, {'is_admin': isAdmin});
  }

  Future<bool> updateEnabled(ManagedMember member, bool isEnabled) {
    return _patch(member.id, {'is_enabled': isEnabled});
  }

  Future<bool> deleteMember(ManagedMember member) async {
    if (!_isCurrentSession() || !_session.isReal) return false;
    state = state.copyWith(mutatingId: member.id, error: null);
    try {
      await _apiClient.delete('/auth/members/${member.id}');
      if (!_isCurrentSession()) return false;
      state = state.copyWith(
        mutatingId: null,
        members: state.members.where((item) => item.id != member.id).toList(),
        error: null,
      );
      return true;
    } catch (error) {
      if (!_isCurrentSession()) return false;
      state = state.copyWith(
        mutatingId: null,
        error: userFacingError(error, fallback: '删除成员失败，请稍后重试'),
      );
      return false;
    }
  }

  Future<bool> _patch(String id, Map<String, dynamic> body) async {
    if (!_isCurrentSession() || !_session.isReal) return false;
    state = state.copyWith(mutatingId: id, error: null);
    try {
      await _apiClient.patch('/auth/members/$id', body: body);
      if (!_isCurrentSession()) return false;
      state = state.copyWith(mutatingId: null, error: null);
      await refresh();
      if (!_isCurrentSession()) return false;
      return state.error == null;
    } catch (error) {
      if (!_isCurrentSession()) return false;
      state = state.copyWith(
        mutatingId: null,
        error: userFacingError(error, fallback: '更新成员失败，请稍后重试'),
      );
      return false;
    }
  }
}

final deviceManagementProvider =
    StateNotifierProvider<DeviceManagementNotifier, DeviceManagementState>(
  (ref) => DeviceManagementNotifier(ref),
);

final memberManagementProvider =
    StateNotifierProvider<MemberManagementNotifier, MemberManagementState>(
  (ref) => MemberManagementNotifier(ref),
);
