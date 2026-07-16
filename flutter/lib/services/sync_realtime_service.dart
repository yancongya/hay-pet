import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../api/endpoints.dart';
import '../utils/user_facing_error.dart';

enum SyncRealtimeStatus { disconnected, connecting, connected, error }

class SyncRealtimeState {
  const SyncRealtimeState({
    this.status = SyncRealtimeStatus.disconnected,
    this.lastEventAt,
    this.reconnectAttempts = 0,
    this.error,
  });

  final SyncRealtimeStatus status;
  final DateTime? lastEventAt;
  final int reconnectAttempts;
  final String? error;

  SyncRealtimeState copyWith({
    SyncRealtimeStatus? status,
    DateTime? lastEventAt,
    int? reconnectAttempts,
    String? error,
  }) {
    return SyncRealtimeState(
      status: status ?? this.status,
      lastEventAt: lastEventAt ?? this.lastEventAt,
      reconnectAttempts: reconnectAttempts ?? this.reconnectAttempts,
      error: error,
    );
  }
}

class SyncRealtimeService {
  SyncRealtimeService({
    required Future<void> Function() onRemoteChange,
    String apiBaseUrl = hayPetApiBaseUrl,
  })  : _onRemoteChange = onRemoteChange,
        _apiBaseUrl = apiBaseUrl;

  final Future<void> Function() _onRemoteChange;
  final String _apiBaseUrl;
  Timer? _debounce;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  SyncRealtimeState _state = const SyncRealtimeState();
  bool _enabled = false;
  String? _token;
  String? _deviceId;

  SyncRealtimeState get state => _state;

  Future<SyncRealtimeState> connect({
    required bool enabled,
    String? token,
    String? deviceId,
  }) async {
    _enabled = enabled;
    _token = token;
    _deviceId = deviceId;
    if (!enabled) {
      return disconnect();
    }
    if (token == null || token.trim().isEmpty || token == 'demo-token') {
      _state = const SyncRealtimeState(
        status: SyncRealtimeStatus.disconnected,
        error: '缺少有效的登录账号',
      );
      return _state;
    }
    _state = _state.copyWith(status: SyncRealtimeStatus.connecting);
    try {
      _reconnectTimer?.cancel();
      await _subscription?.cancel();
      await _channel?.sink.close();
      final uri = _wsUri(token);
      final channel = WebSocketChannel.connect(uri);
      _channel = channel;
      _subscription = channel.stream.listen(
        _handleMessage,
        onError: (error) {
          _state = SyncRealtimeState(
            status: SyncRealtimeStatus.error,
            lastEventAt: _state.lastEventAt,
            reconnectAttempts: _state.reconnectAttempts,
            error: userFacingError(error, fallback: '实时同步连接失败，稍后将自动重试'),
          );
          _scheduleReconnect();
        },
        onDone: () {
          if (_state.status == SyncRealtimeStatus.connected) {
            _state = SyncRealtimeState(
              status: SyncRealtimeStatus.disconnected,
              lastEventAt: _state.lastEventAt,
              reconnectAttempts: _state.reconnectAttempts,
            );
          }
          _scheduleReconnect();
        },
      );
      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        _send({'type': 'ping'});
      });
      _state = _state.copyWith(status: SyncRealtimeStatus.connected);
    } catch (error) {
      _state = SyncRealtimeState(
        status: SyncRealtimeStatus.error,
        lastEventAt: _state.lastEventAt,
        reconnectAttempts: _state.reconnectAttempts,
        error: userFacingError(error, fallback: '实时同步连接失败，稍后将自动重试'),
      );
      _scheduleReconnect();
    }
    return _state;
  }

  SyncRealtimeState disconnect() {
    _debounce?.cancel();
    _debounce = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
    _enabled = false;
    _state = const SyncRealtimeState();
    return _state;
  }

  void dispose() {
    disconnect();
  }

  void notifyRemoteChange() {
    _state = _state.copyWith(
      lastEventAt: DateTime.now(),
      error: null,
    );
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), () {
      _onRemoteChange();
    });
  }

  void handleTestMessage(dynamic message) {
    _handleMessage(message);
  }

  void configureForTest({String? deviceId}) {
    _deviceId = deviceId;
    _state = const SyncRealtimeState(status: SyncRealtimeStatus.connected);
  }

  Uri _wsUri(String token) {
    final apiUri = Uri.parse(_apiBaseUrl);
    final scheme = apiUri.scheme == 'https' ? 'wss' : 'ws';
    return Uri(
      scheme: scheme,
      host: apiUri.host,
      port: apiUri.hasPort ? apiUri.port : null,
      path: '/ws',
      queryParameters: {'token': token},
    );
  }

  void _handleMessage(dynamic message) {
    try {
      final decoded = message is String ? jsonDecode(message) : message;
      if (decoded is Map && decoded['type'] == 'sync_change') {
        if (_isSelfEvent(decoded)) return;
        notifyRemoteChange();
      }
    } catch (error) {
      _state = SyncRealtimeState(
        status: SyncRealtimeStatus.error,
        lastEventAt: _state.lastEventAt,
        reconnectAttempts: _state.reconnectAttempts,
        error: userFacingError(error, fallback: '收到的实时同步消息格式错误'),
      );
    }
  }

  void _send(Map<String, dynamic> data) {
    try {
      _channel?.sink.add(jsonEncode(data));
    } catch (_) {
      // Ping failures will be reflected by stream onError/onDone.
    }
  }

  bool _isSelfEvent(Map<dynamic, dynamic> decoded) {
    final eventDeviceId = decoded['device_id']?.toString();
    return eventDeviceId != null &&
        eventDeviceId.isNotEmpty &&
        _deviceId != null &&
        eventDeviceId == _deviceId;
  }

  void _scheduleReconnect() {
    if (!_enabled || _token == null || _token!.trim().isEmpty) return;
    _reconnectTimer?.cancel();
    final nextAttempt = (_state.reconnectAttempts + 1).clamp(1, 6);
    final delaySeconds = 1 << (nextAttempt - 1);
    _state = _state.copyWith(
      status: SyncRealtimeStatus.connecting,
      reconnectAttempts: nextAttempt,
    );
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      connect(enabled: _enabled, token: _token, deviceId: _deviceId);
    });
  }
}
