import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'l10n/app_localizations.dart';
import 'providers/settings_providers.dart';
import 'providers/appearance_provider.dart';
import 'providers/pet_config_provider.dart';
import 'providers/sync_backup_provider.dart';
import 'theme/theme.dart';
import 'screens/home/home_screen.dart';
import 'services/app_lock_service.dart';
import 'services/app_build_info.dart';
import 'services/patch_update_service.dart';
import 'services/full_release_service.dart';
import 'widgets/common/patch_ready_notice.dart';

class HayPetApp extends ConsumerWidget {
  const HayPetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(syncBackupProvider.notifier);
    final settings = ref.watch(settingsProvider);
    final appearance = ref.watch(appearanceProvider);

    return MaterialApp(
      title: 'HeyPet',
      debugShowCheckedModeBanner: false,
      theme:
          HayPetTheme.forBrightness(Brightness.light, appearance: appearance),
      darkTheme:
          HayPetTheme.forBrightness(Brightness.dark, appearance: appearance),
      themeMode: settings.materialThemeMode,
      locale: settings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _PatchLifecycle(
          child: _AppLockGate(child: PatchReadyNotice(child: HomeScreen()))),
    );
  }
}

class _PatchLifecycle extends ConsumerStatefulWidget {
  const _PatchLifecycle({required this.child});
  final Widget child;

  @override
  ConsumerState<_PatchLifecycle> createState() => _PatchLifecycleState();
}

class _PatchLifecycleState extends ConsumerState<_PatchLifecycle> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _check);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Warm version metadata without blocking realtime registration or launch.
        unawaited(ref.read(appBuildInfoProvider.future));
        _check();
      }
    });
  }

  void _check() {
    if (mounted) {
      unawaited(ref
          .read(patchUpdateProvider.notifier)
          .checkAndDownload(automatic: true));
      unawaited(ref.read(fullReleaseProvider.notifier).check(automatic: true));
      unawaited(ref.read(petConfigProvider.notifier).refreshIfStale());
    }
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _AppLockGate extends StatefulWidget {
  const _AppLockGate({required this.child});

  final Widget child;

  @override
  State<_AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<_AppLockGate>
    with WidgetsBindingObserver {
  final AppLockService _service = AppLockService();
  bool _locked = false;
  bool _authenticating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInitialLock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadInitialLock() async {
    final enabled = await _service.isEnabled();
    if (mounted) setState(() => _locked = enabled);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _service.recordBackgroundAt();
    } else if (state == AppLifecycleState.resumed) {
      _service.shouldLock().then((value) {
        if (mounted && value) setState(() => _locked = true);
      });
    }
  }

  Future<void> _unlock() async {
    if (_authenticating) return;
    setState(() => _authenticating = true);
    final success = await _service.authenticate();
    if (!mounted) return;
    setState(() {
      _authenticating = false;
      if (success) _locked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_locked) return widget.child;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 56),
                const SizedBox(height: 16),
                Text('HeyPet 已锁定',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('使用生物识别或设备密码继续查看宠物数据'),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const ValueKey('app-lock-unlock'),
                  onPressed: _authenticating ? null : _unlock,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(_authenticating ? '验证中…' : '解锁'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
