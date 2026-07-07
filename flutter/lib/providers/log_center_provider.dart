import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/record_projection.dart';
import 'developer_settings_provider.dart';
import 'sync_backup_provider.dart';
import 'unified_records_provider.dart';

enum LogCenterFilter { all, system, sync, aiMcp }

class LogCenterEntry {
  const LogCenterEntry({
    required this.id,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    this.status,
  });

  final String id;
  final LogCenterFilter category;
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final String? status;
}

class LogCenterState {
  const LogCenterState({
    required this.entries,
    required this.systemCount,
    required this.syncCount,
    required this.aiMcpCount,
  });

  final List<LogCenterEntry> entries;
  final int systemCount;
  final int syncCount;
  final int aiMcpCount;
}

final logCenterProvider = Provider<LogCenterState>((ref) {
  final records = ref.watch(unifiedRecordsProvider);
  final sync = ref.watch(syncBackupProvider);
  final developer = ref.watch(developerSettingsProvider);
  final entries = <LogCenterEntry>[];

  final systemRecords = records.where(_isSystemRecord).toList();
  for (final record in systemRecords) {
    entries.add(
      LogCenterEntry(
        id: 'system-${record.id}',
        category: LogCenterFilter.system,
        title: record.title,
        subtitle: record.subtitle,
        timestamp: record.date,
        status: record.trailing,
      ),
    );
  }

  if (sync.lastSyncAt != null ||
      sync.error != null ||
      sync.lastPulledChanges != null) {
    entries.add(
      LogCenterEntry(
        id: 'sync-last',
        category: LogCenterFilter.sync,
        title: sync.error == null ? '账号云同步' : '同步失败',
        subtitle: sync.error ??
            '拉取 ${sync.lastPulledChanges ?? 0} 条变更，cursor ${sync.lastSyncCursor ?? 0}',
        timestamp: sync.lastSyncAt ?? DateTime.now(),
        status: sync.error == null ? 'ok' : 'error',
      ),
    );
  }
  if (sync.lastBackupAt != null) {
    entries.add(
      LogCenterEntry(
        id: 'backup-last',
        category: LogCenterFilter.sync,
        title: '快照备份',
        subtitle: sync.lastBackupFileName ?? '最近上传快照',
        timestamp: sync.lastBackupAt!,
        status: 'backup',
      ),
    );
  }

  for (final call in developer.calls) {
    entries.add(
      LogCenterEntry(
        id: 'mcp-${call.id}',
        category: LogCenterFilter.aiMcp,
        title: call.toolName,
        subtitle: [
          call.patName ?? call.patPrefix ?? 'PAT',
          if (call.durationMs != null) '${call.durationMs}ms',
          call.errorMessage ?? call.argsSummary ?? '',
        ].where((item) => item.trim().isNotEmpty).join(' · '),
        timestamp: call.calledAt ?? DateTime.now(),
        status: call.status,
      ),
    );
  }

  entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return LogCenterState(
    entries: entries,
    systemCount: systemRecords.length,
    syncCount:
        entries.where((entry) => entry.category == LogCenterFilter.sync).length,
    aiMcpCount: developer.calls.length,
  );
});

bool _isSystemRecord(UnifiedRecord record) {
  if (record.isSystemLog) return true;
  final raw = record.raw;
  final text = raw.toString();
  return text.contains('profile_change') ||
      text.contains('settings_change') ||
      text.contains('system');
}
