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
    this.authCloseCode,
    this.authStatusCode,
  });

  final SyncRealtimeStatus status;
  final DateTime? lastEventAt;
  final int reconnectAttempts;
  final String? error;
  final int? authCloseCode;
  final int? authStatusCode;

  bool get isAuthenticationRejected => authStatusCode != null;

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
      authCloseCode: authCloseCode,
      authStatusCode: authStatusCode,
    );
  }
}

class SyncRealtimeService {
  SyncRealtimeService({
    required Future<void> Function() onRemoteChange,
    String apiBaseUrl = hayPetApiBaseUrl,
    WebSocketChannel Function(Uri)? channelFactory,
    void Function(SyncRealtimeState, String?)? onStateChanged,
  })  : _onRemoteChange = onRemoteChange,
        _apiBaseUrl = apiBaseUrl,
        _channelFactory = channelFactory ?? WebSocketChannel.connect,
        _onStateChanged = onStateChanged;

  final Future<void> Function() _onRemoteChange;
  final String _apiBaseUrl;
  final WebSocketChannel Function(Uri) _channelFactory;
  final void Function(SyncRealtimeState, String?)? _onStateChanged;
  Timer? _debounce;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  SyncRealtimeState _state = const SyncRealtimeState();
  bool _enabled = false;
  String? _token;
  String? _deviceId;
  String? _rejectedToken;
  SyncRealtimeState? _rejection;
  int _generation = 0;

  SyncRealtimeState get state => _state;

  void _setState(SyncRealtimeState value) {
    _state = value;
    _onStateChanged?.call(value, _token);
  }

  Future<SyncRealtimeState> connect({
    required bool enabled,
    String? token,
    String? deviceId,
  }) async {
    final generation = ++_generation;
    _enabled = enabled;
    _token = token;
    _deviceId = deviceId;
    if (!enabled) {
      return disconnect();
    }
    if (token == null || token.trim().isEmpty || token == 'demo-token') {
      disconnect();
      _setState(const SyncRealtimeState(
        status: SyncRealtimeStatus.disconnected,
        error: '缺少有效的登录账号',
      ));
      return _state;
    }
    if (token == _rejectedToken) {
      _enabled = false;
      _setState(_rejection!);
      return _state;
    }
    _rejectedToken = null;
    _rejection = null;
    _setState(SyncRealtimeState(
      status: SyncRealtimeStatus.connecting,
      lastEventAt: _state.lastEventAt,
      reconnectAttempts: _state.reconnectAttempts,
    ));
    try {
      _reconnectTimer?.cancel();
      _pingTimer?.cancel();
      _debounce?.cancel();
      final previousSubscription = _subscription;
      final previousChannel = _channel;
      _subscription = null;
      _channel = null;
      // A previous handshake may still be pending; it must not block a new session.
      unawaited(_closeTransport(previousSubscription, previousChannel));
      if (generation != _generation) return _state;
      final uri = _wsUri(token);
      final channel = _channelFactory(uri);
      _channel = channel;
      bool isCurrent() =>
          generation == _generation && identical(_channel, channel);
      _subscription = channel.stream.listen(
        (message) {
          if (isCurrent()) _handleMessage(message);
        },
        onError: (error) {
          if (!isCurrent()) return;
          if (_isAuthClose(channel.closeCode)) {
            _rejectAuthentication(channel.closeCode!);
            return;
          }
          _setState(SyncRealtimeState(
            status: SyncRealtimeStatus.error,
            lastEventAt: _state.lastEventAt,
            reconnectAttempts: _state.reconnectAttempts,
            error: userFacingError(error, fallback: '实时同步连接失败，稍后将自动重试'),
          ));
          _scheduleReconnect();
        },
        onDone: () {
          if (!isCurrent()) return;
          _pingTimer?.cancel();
          if (_isAuthClose(channel.closeCode)) {
            _rejectAuthentication(channel.closeCode!);
            return;
          }
          ++_generation;
          if (_state.status == SyncRealtimeStatus.connected) {
            _setState(SyncRealtimeState(
              status: SyncRealtimeStatus.disconnected,
              lastEventAt: _state.lastEventAt,
              reconnectAttempts: _state.reconnectAttempts,
            ));
          }
          _scheduleReconnect();
        },
      );
      await channel.ready.timeout(const Duration(seconds: 10));
      if (!isCurrent()) return _state;
      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        _send({'type': 'ping'});
      });
      _setState(_state.copyWith(status: SyncRealtimeStatus.connected));
      _schedulePull();
    } catch (error) {
      if (generation != _generation) return _state;
      _setState(SyncRealtimeState(
        status: SyncRealtimeStatus.error,
        lastEventAt: _state.lastEventAt,
        reconnectAttempts: _state.reconnectAttempts,
        error: userFacingError(error, fallback: '实时同步连接失败，稍后将自动重试'),
      ));
      _scheduleReconnect();
    }
    return _state;
  }

  SyncRealtimeState disconnect() {
    ++_generation;
    _debounce?.cancel();
    _debounce = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    unawaited(_closeTransport(_subscription, _channel));
    _subscription = null;
    _channel = null;
    _enabled = false;
    _setState(const SyncRealtimeState());
    return _state;
  }

  void dispose() {
    disconnect();
  }

  void notifyRemoteChange() {
    if (!_enabled || _state.isAuthenticationRejected) return;
    _setState(_state.copyWith(
      lastEventAt: DateTime.now(),
      error: null,
    ));
    _schedulePull();
  }

  void _schedulePull() {
    final generation = _generation;
    if (_debounce?.isActive == true) return;
    _debounce = Timer(const Duration(milliseconds: 900), () {
      if (_enabled && generation == _generation) _onRemoteChange();
    });
  }

  void handleTestMessage(dynamic message) {
    _handleMessage(message);
  }

  void configureForTest({String? deviceId}) {
    _enabled = true;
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
      _setState(SyncRealtimeState(
        status: SyncRealtimeStatus.error,
        lastEventAt: _state.lastEventAt,
        reconnectAttempts: _state.reconnectAttempts,
        error: userFacingError(error, fallback: '收到的实时同步消息格式错误'),
      ));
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
    if (!_enabled ||
        _token == null ||
        _token!.trim().isEmpty ||
        _token == _rejectedToken) {
      return;
    }
    _reconnectTimer?.cancel();
    final nextAttempt = (_state.reconnectAttempts + 1).clamp(1, 6);
    final delaySeconds = 1 << (nextAttempt - 1);
    _setState(_state.copyWith(
      status: SyncRealtimeStatus.connecting,
      reconnectAttempts: nextAttempt,
      error: _state.error,
    ));
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      connect(enabled: _enabled, token: _token, deviceId: _deviceId);
    });
  }

  bool _isAuthClose(int? code) => code == 4001 || code == 4003;

  Future<void> _closeTransport(
    StreamSubscription<dynamic>? subscription,
    WebSocketChannel? channel,
  ) async {
    try {
      await subscription?.cancel();
      await channel?.sink.close();
    } catch (_) {
      // Cleanup of an obsolete transport cannot change the active connection.
    }
  }

  SyncRealtimeState rejectAccount({
    required String token,
    required int statusCode,
  }) {
    if (statusCode != 401 && statusCode != 403) {
      throw ArgumentError.value(statusCode, 'statusCode');
    }
    _token = token;
    _rejectAuthentication(statusCode == 403 ? 4003 : 4001, fromHttp: true);
    return _state;
  }

  void _rejectAuthentication(int code, {bool fromHttp = false}) {
    ++_generation;
    _rejectedToken = _token;
    _enabled = false;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _debounce?.cancel();
    unawaited(_closeTransport(_subscription, _channel));
    _subscription = null;
    _channel = null;
    final rejection = SyncRealtimeState(
      status: SyncRealtimeStatus.error,
      lastEventAt: _state.lastEventAt,
      authCloseCode: fromHttp ? null : code,
      authStatusCode: code == 4003 ? 403 : 401,
      error: code == 4003 ? '账号已被禁用或无权访问，请重新登录' : '登录状态已失效，请重新登录',
    );
    _rejection = rejection;
    _setState(rejection);
  }
}
