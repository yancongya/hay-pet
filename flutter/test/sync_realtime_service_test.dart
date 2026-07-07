import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/services/sync_realtime_service.dart';

void main() {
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
