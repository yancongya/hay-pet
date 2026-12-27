import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/patch_update_service.dart';
import '../../services/full_release_service.dart';

// A pending transition is announced at most once per process, even if the
// unlocked subtree is remounted. Never persist a dismissal across cold starts.
final _announcedPatchTransitions = StateProvider<Set<(int?, int?)>>(
  (ref) => <(int?, int?)>{},
);

final _announcedFullReleases = StateProvider<Set<int>>((ref) => <int>{});

/// Non-modal OTA notification. Contains no restart or process termination.
/// Mount inside the application lock gate so the notice never opens a route
/// or moves focus while the app is locked.
class PatchReadyNotice extends ConsumerWidget {
  const PatchReadyNotice({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patch = ref.watch(patchUpdateProvider);
    final transition = (patch.current, patch.next);
    if (patch.phase == PatchPhase.restartRequired &&
        patch.current != patch.next &&
        !ref.read(_announcedPatchTransitions).contains(transition)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        final latest = ref.read(patchUpdateProvider);
        if (latest.phase != PatchPhase.restartRequired ||
            (latest.current, latest.next) != transition ||
            latest.current == latest.next) {
          return;
        }
        final announced = ref.read(_announcedPatchTransitions);
        if (announced.contains(transition)) return;

        final messenger = ScaffoldMessenger.maybeOf(context);
        if (messenger == null) return;
        final rollback = latest.next == null;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              rollback ? '补丁已撤回，保存当前操作后重启应用即可恢复基包。' : '热更新已下载，保存当前操作后重启应用即可生效。',
            ),
            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: '稍后',
              onPressed: () {},
            ),
          ),
        );
        ref.read(_announcedPatchTransitions.notifier).state = {
          ...announced,
          transition,
        };
      });
    }
    final full = ref.watch(fullReleaseProvider);
    final version = full.release;
    // If both arrive together, defer the full-package prompt until the
    // pending signed patch has been handled. The About row stays available.
    if (patch.phase != PatchPhase.restartRequired &&
        full.phase == FullReleasePhase.available &&
        version != null &&
        !ref.read(_announcedFullReleases).contains(version.buildNumber)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        final latest = ref.read(fullReleaseProvider);
        if (latest.phase != FullReleasePhase.available ||
            latest.release?.buildNumber != version.buildNumber ||
            ref.read(patchUpdateProvider).phase == PatchPhase.restartRequired) {
          return;
        }
        final announced = ref.read(_announcedFullReleases);
        final messenger = ScaffoldMessenger.maybeOf(context);
        if (announced.contains(version.buildNumber) || messenger == null) {
          return;
        }
        messenger.showSnackBar(SnackBar(
          content: Text('新版 APK ${version.version} 可用，请下载覆盖安装。'),
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: '查看下载',
            onPressed: () async {
              if (!context.mounted) return;
              final ok = await ref
                  .read(fullReleaseProvider.notifier)
                  .openDownloadPage();
              if (!ok && context.mounted) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(content: Text('无法打开下载页，请稍后在关于页重试。')),
                );
              }
            },
          ),
        ));
        ref.read(_announcedFullReleases.notifier).state = {
          ...announced,
          version.buildNumber,
        };
      });
    }
    return child;
  }
}
