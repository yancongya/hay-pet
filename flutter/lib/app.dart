import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'theme/theme.dart';
import 'screens/home/home_screen.dart';

class HayPetApp extends ConsumerWidget {
  const HayPetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Hay!Pet',
      debugShowCheckedModeBanner: false,
      theme: HayPetTheme.light,
      darkTheme: HayPetTheme.dark,
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}
