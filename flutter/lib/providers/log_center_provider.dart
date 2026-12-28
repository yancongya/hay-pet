import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_providers.dart';
import '../utils/record_projection.dart';
import 'data_mode_provider.dart';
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
            '拉取 ${sync.lastPulledChanges ?? 0} 条变更，同步位置 ${sync.lastSyncCursor ?? 0}',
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

final remoteLogCenterProvider = FutureProvider<LogCenterState?>((ref) async {
  if (!ref.watch(dataModeProvider).isReal) return null;
  final response = await ref
      .watch(accountApiClientProvider)
      .get('/logs?limit=200') as Map<String, dynamic>;
  final rawItems = (response['items'] as List<dynamic>? ?? const []);
  final entries = rawItems.map((raw) {
    final item = Map<String, dynamic>.from(raw as Map);
    return LogCenterEntry(
      id: item['id']?.toString() ?? '',
      category: switch (item['category']?.toString()) {
        'system' => LogCenterFilter.system,
        'sync' => LogCenterFilter.sync,
        _ => LogCenterFilter.aiMcp,
      },
      title: item['title']?.toString() ?? '日志',
      subtitle: item['detail']?.toString() ?? '',
      timestamp: DateTime.tryParse(item['timestamp']?.toString() ?? '') ??
          DateTime.now(),
      status: item['status']?.toString(),
    );
  }).toList();
  final counts = Map<String, dynamic>.from(response['counts'] as Map? ?? {});
  return LogCenterState(
    entries: entries,
    systemCount: (counts['system'] as num?)?.toInt() ?? 0,
    syncCount: (counts['sync'] as num?)?.toInt() ?? 0,
    aiMcpCount: (counts['ai_mcp'] as num?)?.toInt() ?? 0,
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
