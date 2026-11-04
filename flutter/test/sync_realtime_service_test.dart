import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/services/sync_realtime_service.dart';

import 'support/fake_websocket_channel.dart';

void main() {
  for (final code in [4001, 4003]) {
    testWidgets('$code stops retries and pending pulls until a new token',
        (tester) async {
      final channels = <FakeWebSocketChannel>[];
      final states = <SyncRealtimeState>[];
      var pulls = 0;
      final service = SyncRealtimeService(
        onRemoteChange: () async => pulls++,
        channelFactory: (_) {
          final channel = FakeWebSocketChannel();
          channels.add(channel);
          return channel;
        },
        onStateChanged: (state, _) => states.add(state),
      );
      await service.connect(enabled: true, token: 'old-token');
      channels.single.receive('{"type":"sync_change"}');
      await tester.pump();
      await channels.single.closeFromServer(code);
      await tester.pump(const Duration(minutes: 2));
      expect(channels, hasLength(1));
      expect(pulls, 0);
      expect(service.state.status, SyncRealtimeStatus.error);
      expect(service.state.authCloseCode, code);
      expect(service.state.error, contains('请重新登录'));
      expect(states.last.authCloseCode, code);
      expect(channels.single.sent, isEmpty);

      service.disconnect();
      await service.connect(enabled: true, token: 'old-token');
      await tester.pump(const Duration(minutes: 2));
      expect(channels, hasLength(1));
      expect(service.state.authCloseCode, code);

      await service.connect(enabled: true, token: 'new-token');
      expect(channels, hasLength(2));
      expect(service.state.status, SyncRealtimeStatus.connected);
      expect(service.state.authCloseCode, isNull);
      expect(service.state.error, isNull);
      service.dispose();
    });
  }

  testWidgets('ordinary network disconnect still retries', (tester) async {
    final channels = <FakeWebSocketChannel>[];
    final service = SyncRealtimeService(
      onRemoteChange: () async {},
      channelFactory: (_) {
        final channel = FakeWebSocketChannel();
        channels.add(channel);
        return channel;
      },
    );
    await service.connect(enabled: true, token: 'valid-token');
    await channels.single.closeFromServer(1006);
    expect(service.state.authCloseCode, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(channels, hasLength(2));
    expect(service.state.status, SyncRealtimeStatus.connected);
    service.dispose();
  });

  testWidgets('old handshake cannot overwrite a newer connection',
      (tester) async {
    final ready = Completer<void>();
    final channels = <FakeWebSocketChannel>[];
    final service = SyncRealtimeService(
      onRemoteChange: () async {},
      channelFactory: (_) {
        final channel =
            FakeWebSocketChannel(ready: channels.isEmpty ? ready.future : null);
        channels.add(channel);
        return channel;
      },
    );
    final oldConnection = service.connect(enabled: true, token: 'old-token');
    await tester.pump();
    expect(service.state.status, SyncRealtimeStatus.connecting);
    await service.connect(enabled: true, token: 'new-token');
    ready.completeError(StateError('old handshake failed'));
    await oldConnection;
    expect(service.state.status, SyncRealtimeStatus.connected);
    expect(service.state.error, isNull);
    await tester.pump(const Duration(seconds: 3));
    expect(channels, hasLength(2));
    service.dispose();
  });

  test('SyncRealtimeService ignores self-device sync events', () async {
    var pulls = 0;
    final service = SyncRealtimeService(onRemoteChange: () async {
      pulls += 1;
    });

    service.configureForTest(deviceId: 'device-a');
    service.handleTestMessage(jsonEncode({
      'type': 'sync_change',
      'device_id': 'device-a',
      'entity_type': 'weight',
      'entity_id': 'w1',
      'action': 'update',
    }));
    await Future<void>.delayed(const Duration(milliseconds: 1000));

    expect(pulls, 0);
    service.dispose();
  });

  test('SyncRealtimeService debounces remote sync events', () async {
    final completer = Completer<void>();
    var pulls = 0;
    final service = SyncRealtimeService(onRemoteChange: () async {
      pulls += 1;
      if (!completer.isCompleted) completer.complete();
    });

    service.configureForTest(deviceId: 'device-a');
    service.handleTestMessage(jsonEncode({
      'type': 'sync_change',
      'device_id': 'device-b',
      'entity_type': 'weight',
      'entity_id': 'w1',
      'action': 'update',
    }));

    await completer.future.timeout(const Duration(seconds: 2));
    expect(pulls, 1);
    expect(service.state.lastEventAt, isNotNull);
    service.dispose();
  });
}
