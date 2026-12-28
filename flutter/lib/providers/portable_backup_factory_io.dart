import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/backup_export_package.dart';
import '../services/native_backup_package.dart';
import 'portable_backup_provider.dart';
import 'account_storage_providers.dart';
import 'database_providers.dart';
import 'native_media_providers.dart';
import 'session_providers.dart';
import 'pet_providers.dart';
import 'weight_providers.dart';
import 'expense_providers.dart';
import 'event_providers.dart';
import 'photo_providers.dart';
import 'settings_providers.dart';
import 'user_tag_providers.dart';

PortableBackupAdapter createPortableBackupAdapter(Ref ref) =>
    _NativeBackupAdapter(ref);

class _NativeBackupAdapter implements PortableBackupAdapter {
  _NativeBackupAdapter(this.ref);
  final Ref ref;
  @override
  bool get available =>
      ref.read(sessionProvider).isVisitor && !ref.read(sessionProvider).loading;
  @override
  Future<HayPetBackupPackage> capture() {
    if (!available) throw StateError('请先启用本机备份模式');
    final session = ref.read(sessionProvider);
    final scope = ref.read(accountStorageScopeProvider);
    final db = ref.read(databaseProvider);
    final store = ref.read(nativeMediaStoreProvider);
    return PortableNativeBackup.capture(db, scope, store,
        isCurrent: () =>
            identical(ref.read(sessionProvider), session) &&
            identical(ref.read(databaseProvider), db));
  }

  @override
  PortableRestorePreview preview(Uint8List bytes) {
    if (!available) throw StateError('请先启用本机备份模式');
    final package = PortableNativeBackup.parse(bytes);
    final s = package.snapshot;
    final session = ref.read(sessionProvider);
    final scope = ref.read(accountStorageScopeProvider);
    final db = ref.read(databaseProvider);
    final store = ref.read(nativeMediaStoreProvider);
    bool current() =>
        identical(ref.read(sessionProvider), session) &&
        identical(ref.read(databaseProvider), db);
    return PortableRestorePreview(
        summary:
            '宠物 ${s.pets.length} · 体重 ${s.weights.length} · 花费 ${s.expenses.length} · 事件 ${s.events.length} · 相册 ${s.photos.length} · 标签 ${s.tags.length} · 附件 ${package.media.length}\n\n仅新增或跳过完全相同记录。存在冲突时整次恢复回滚；保留已有本机设置。',
        restore: () async {
          if (!current()) throw StateError('数据空间已改变');
          final result =
              await package.restore(db, scope, store, isCurrent: current);
          if (!current()) return '已完成备份恢复，请返回原本机空间查看';
          ref.invalidate(petStateProvider);
          ref.invalidate(weightStateProvider);
          ref.invalidate(expenseStateProvider);
          ref.invalidate(eventStateProvider);
          ref.invalidate(photoStateProvider);
          ref.invalidate(settingsProvider);
          ref.invalidate(userTagsProvider);
          return '恢复完成：新增 ${result.added} 条，重复 ${result.duplicates} 条；${result.preservedLocalSettings ? '已保留原设置' : '已恢复备份设置'}';
        });
  }
}
