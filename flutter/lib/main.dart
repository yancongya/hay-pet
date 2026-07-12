import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'services/lesson_alarm_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LessonAlarmService.initialize();
  runApp(
    const ProviderScope(
      child: HayPetApp(),
    ),
  );
}
