import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'services/lesson_alarm_service.dart';
import 'services/server_endpoint_store.dart';
import 'services/session_credential_store.dart';
import 'providers/server_endpoints_provider.dart';
import 'package:flutter/foundation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LessonAlarmService.initialize();
  final endpoints =
      await const ServerEndpointStore().load(allowLocalHttp: !kReleaseMode);
  // Bind pre-upgrade credentials to their existing backend before providers can send requests.
  final credentials = SessionCredentialStore();
  final legacy = await credentials.read(endpoints.effective);
  if (legacy.legacy) {
    try {
      await credentials.write(endpoints.effective, legacy,
          isCurrent: () => true);
    } catch (_) {
      // Old credentials remain usable only on the original, unconfigured backend.
    }
  }
  runApp(
    ProviderScope(
      overrides: [initialServerEndpointsProvider.overrideWithValue(endpoints)],
      child: const HayPetApp(),
    ),
  );
}
