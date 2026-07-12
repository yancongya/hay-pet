import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client.dart';
import '../services/device_registration_service.dart';
import 'data_mode_provider.dart';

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
  DeviceManagementNotifier(this._ref) : super(const DeviceManagementState()) {
    refresh();
  }

  final Ref _ref;
  final DeviceRegistrationService _deviceRegistrationService =
      DeviceRegistrationService();

  Future<void> refresh() async {
    final dataMode = _ref.read(dataModeProvider);
    if (!dataMode.isReal) {
      state = const DeviceManagementState(loading: false);
      return;
    }
    state = state.copyWith(loading: true, error: null);
    try {
      final deviceId = await _deviceRegistrationService.ensureRegistered();
      if (deviceId != null && deviceId.isNotEmpty) {
        state = state.copyWith(currentDeviceId: deviceId);
        await _heartbeatCurrentDevice(updateLoading: false);
      }
      final data = await apiClient.get(
        '/devices?view=${state.viewMode.queryValue}&active_within_days=30',
      );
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
      state = state.copyWith(loading: false, error: error.toString());
    }
  }

  Future<void> setViewMode(DeviceViewMode viewMode) async {
    if (state.viewMode == viewMode) return;
    state = state.copyWith(viewMode: viewMode);
    await refresh();
  }

  Future<bool> heartbeatCurrentDevice() {
    return _heartbeatCurrentDevice();
  }

  Future<bool> _heartbeatCurrentDevice({bool updateLoading = true}) async {
    final dataMode = _ref.read(dataModeProvider);
    if (!dataMode.isReal) return false;

    if (updateLoading) {
      state = state.copyWith(heartbeating: true, error: null);
    }
    try {
      final ok = await _deviceRegistrationService.heartbeat(
        deviceId: state.currentDeviceId,
      );
      final deviceId = await _deviceRegistrationService.getCurrentDeviceId();
      state = state.copyWith(
        heartbeating: false,
        currentDeviceId: deviceId,
        lastHeartbeatAt: ok ? DateTime.now() : state.lastHeartbeatAt,
        error: null,
      );
      return ok;
    } catch (error) {
      state = state.copyWith(heartbeating: false, error: error.toString());
      return false;
    }
  }

  Future<bool> revoke(String id) async {
    state = state.copyWith(revokingId: id, error: null);
    try {
      await apiClient.post('/devices/$id/revoke');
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
      state = state.copyWith(revokingId: null, error: error.toString());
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
    this.mutatingId,
    this.error,
    this.members = const [],
    this.storageByUser = const {},
  });

  final bool loading;
  final String? mutatingId;
  final String? error;
  final List<ManagedMember> members;
  final Map<String, ManagedAccountStorage> storageByUser;

  int get adminCount => members.where((member) => member.isAdmin).length;
  int get enabledCount => members.where((member) => member.isEnabled).length;

  MemberManagementState copyWith({
    bool? loading,
    String? mutatingId,
    String? error,
    List<ManagedMember>? members,
    Map<String, ManagedAccountStorage>? storageByUser,
  }) {
    return MemberManagementState(
      loading: loading ?? this.loading,
      mutatingId: mutatingId,
      error: error,
      members: members ?? this.members,
      storageByUser: storageByUser ?? this.storageByUser,
    );
  }
}

class ManagedAccountStorage {
  const ManagedAccountStorage({
    required this.petCount,
    required this.recordCount,
    required this.mediaBytes,
    required this.totalBytes,
    required this.latestSyncAt,
  });

  final int petCount;
  final int recordCount;
  final int mediaBytes;
  final int totalBytes;
  final DateTime? latestSyncAt;

  factory ManagedAccountStorage.fromJson(Map<String, dynamic> json) {
    return ManagedAccountStorage(
      petCount: (json['pet_count'] as num?)?.toInt() ?? 0,
      recordCount: (json['record_count'] as num?)?.toInt() ?? 0,
      mediaBytes: (json['media_bytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['total_bytes'] as num?)?.toInt() ?? 0,
      latestSyncAt: DateTime.tryParse(json['latest_sync_at']?.toString() ?? ''),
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
  MemberManagementNotifier(this._ref) : super(const MemberManagementState()) {
    refresh();
  }

  final Ref _ref;

  Future<void> refresh() async {
    final dataMode = _ref.read(dataModeProvider);
    if (!dataMode.isReal) {
      state = const MemberManagementState(loading: false);
      return;
    }
    state = state.copyWith(loading: true, error: null);
    try {
      final responses = await Future.wait([
        apiClient.get('/auth/members'),
        apiClient.get('/admin/storage/accounts?page_size=100'),
      ]);
      final data = responses[0];
      final members = data is List
          ? data
              .whereType<Map<String, dynamic>>()
              .map(ManagedMember.fromJson)
              .toList()
          : <ManagedMember>[];
      final storagePage = responses[1] as Map<String, dynamic>;
      final storage = <String, ManagedAccountStorage>{};
      for (final item in storagePage['items'] as List<dynamic>? ?? const []) {
        if (item is! Map<String, dynamic>) continue;
        final userId = item['user_id']?.toString();
        if (userId != null) {
          storage[userId] = ManagedAccountStorage.fromJson(item);
        }
      }
      state = state.copyWith(
        loading: false,
        members: members,
        storageByUser: storage,
        error: null,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: error.toString());
    }
  }

  Future<bool> create(MemberDraft draft) async {
    state = state.copyWith(mutatingId: 'create', error: null);
    try {
      await apiClient.post(
        '/auth/members',
        body: {
          'username': draft.username,
          'email': draft.email,
          'password': draft.password,
          'is_admin': draft.isAdmin,
        },
      );
      state = state.copyWith(mutatingId: null, error: null);
      await refresh();
      return true;
    } catch (error) {
      state = state.copyWith(mutatingId: null, error: error.toString());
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
    state = state.copyWith(mutatingId: member.id, error: null);
    try {
      await apiClient.delete('/auth/members/${member.id}');
      state = state.copyWith(
        mutatingId: null,
        members: state.members.where((item) => item.id != member.id).toList(),
        error: null,
      );
      return true;
    } catch (error) {
      state = state.copyWith(mutatingId: null, error: error.toString());
      return false;
    }
  }

  Future<bool> _patch(String id, Map<String, dynamic> body) async {
    state = state.copyWith(mutatingId: id, error: null);
    try {
      await apiClient.patch('/auth/members/$id', body: body);
      state = state.copyWith(mutatingId: null, error: null);
      await refresh();
      return true;
    } catch (error) {
      state = state.copyWith(mutatingId: null, error: error.toString());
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
