import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/event_record.dart';
import '../models/expense_record.dart';
import '../models/weight_record.dart';
import '../providers/event_providers.dart';
import '../providers/expense_providers.dart';
import '../providers/pet_providers.dart';
import '../providers/settings_providers.dart';
import '../providers/weight_providers.dart';

class HayPetBackupPackage {
  const HayPetBackupPackage({
    required this.fileName,
    required this.bytes,
    required this.mimeType,
    required this.recordCount,
    required this.attachmentCount,
  });

  final String fileName;
  final Uint8List bytes;
  final String mimeType;
  final int recordCount;
  final int attachmentCount;
}

HayPetBackupPackage buildHayPetBackupPackage(Ref ref) {
  final attachments = _collectAttachments(ref);
  final dataBytes = utf8.encode(_prettyJson(_buildDataExport(ref)));
  if (attachments.isEmpty) {
    return HayPetBackupPackage(
      fileName: _exportFileName('json'),
      bytes: Uint8List.fromList(dataBytes),
      mimeType: 'application/json',
      recordCount: _recordCount(ref),
      attachmentCount: 0,
    );
  }

  final archive = Archive();
  final mediaBytes = utf8.encode(_prettyJson({
    'schema': 'haypet.flutter.media-manifest.v1',
    'exported_at': DateTime.now().toIso8601String(),
    'items': attachments,
    'note': '当前 Flutter 记录保存的是媒体路径或 URL。可访问的二进制媒体文件接入文件系统后再内嵌。',
  }));
  archive.addFile(ArchiveFile('haypet-data.json', dataBytes.length, dataBytes));
  archive.addFile(
    ArchiveFile('media-manifest.json', mediaBytes.length, mediaBytes),
  );
  final zipBytes = ZipEncoder().encode(archive);
  if (zipBytes == null) {
    throw StateError('备份压缩包生成失败');
  }
  return HayPetBackupPackage(
    fileName: _exportFileName('zip'),
    bytes: Uint8List.fromList(zipBytes),
    mimeType: 'application/zip',
    recordCount: _recordCount(ref),
    attachmentCount: attachments.length,
  );
}

Map<String, dynamic> _buildDataExport(Ref ref) {
  final petState = ref.read(petStateProvider);
  final weightState = ref.read(weightStateProvider);
  final expenseState = ref.read(expenseStateProvider);
  final eventState = ref.read(eventStateProvider);
  final settings = ref.read(settingsProvider);
  final attachments = _collectAttachments(ref);

  return {
    'schema': 'haypet.flutter.export.v1',
    'exported_at': DateTime.now().toIso8601String(),
    'summary': {
      'pets': petState.pets.length,
      'weights': weightState.records.length,
      'expenses': expenseState.records.length,
      'events': eventState.records.length,
      'attachments': attachments.length,
    },
    'settings': {
      'schema': 'haypet.flutter.config.v1',
      'weight_unit': settings.weightUnit.label,
      'date_format': settings.dateFormat,
      'theme': settings.themeMode.name,
      'language': settings.language.name,
      'show_system_logs': settings.showSystemLogs,
    },
    'pets': petState.pets
        .map((pet) => {
              ...pet.toJson(),
              'created_at': pet.createdAt.toIso8601String(),
              'updated_at': pet.updatedAt.toIso8601String(),
            })
        .toList(),
    'weights': weightState.records.map(_weightToJson).toList(),
    'expenses': expenseState.records.map(_expenseToJson).toList(),
    'events': eventState.records.map(_eventToJson).toList(),
    'attachments': attachments,
    'notes': 'Hay!Pet Flutter cloud backup snapshot.',
  };
}

Map<String, dynamic> _weightToJson(WeightRecord record) {
  return {
    'id': record.id,
    'pet_id': record.petId,
    'weight': record.weight,
    'unit': record.unit,
    'date': record.date,
    'notes': record.notes,
    'images': record.images,
    'created_at': record.createdAt.toIso8601String(),
    'updated_at': record.updatedAt.toIso8601String(),
  };
}

Map<String, dynamic> _expenseToJson(ExpenseRecord record) {
  return {
    'id': record.id,
    'pet_id': record.petId,
    'amount': record.amount,
    'category': record.category,
    'date': record.date,
    'notes': record.notes,
    'images': record.images,
    'created_at': record.createdAt.toIso8601String(),
    'updated_at': record.updatedAt.toIso8601String(),
  };
}

Map<String, dynamic> _eventToJson(EventRecord record) {
  return {
    'id': record.id,
    'pet_id': record.petId,
    'record_type': record.recordType,
    'description': record.description,
    'date': record.date,
    'notes': record.notes,
    'images': record.images,
    'event_category': record.eventCategory,
    'recurrence_type': record.recurrenceType,
    'recurrence_interval': record.recurrenceInterval,
    'reminder_time': record.reminderTime,
    'total_checkins': record.totalCheckins,
    'missed_count': record.missedCount,
    'streak': record.streak,
    'last_checkin_date': record.lastCheckinDate,
    'parent_task_id': record.parentTaskId,
    'checkin_date': record.checkinDate,
    'next_due_date': record.nextDueDate,
    'created_at': record.createdAt.toIso8601String(),
    'updated_at': record.updatedAt.toIso8601String(),
  };
}

List<Map<String, dynamic>> _collectAttachments(Ref ref) {
  final weightState = ref.read(weightStateProvider);
  final expenseState = ref.read(expenseStateProvider);
  final eventState = ref.read(eventStateProvider);
  final items = <Map<String, dynamic>>[];

  for (final record in weightState.records) {
    for (final image in record.images) {
      items.add({'source': '体重记录附件', 'date': record.date, 'path': image});
    }
  }
  for (final record in expenseState.records) {
    for (final image in record.images) {
      items.add({'source': '花费记录附件', 'date': record.date, 'path': image});
    }
  }
  for (final record in eventState.records) {
    for (final image in record.images) {
      items.add({'source': '事件记录附件', 'date': record.date, 'path': image});
    }
  }
  return items;
}

int _recordCount(Ref ref) {
  return ref.read(weightStateProvider).records.length +
      ref.read(expenseStateProvider).records.length +
      ref.read(eventStateProvider).records.length;
}

String _prettyJson(Object data) {
  return const JsonEncoder.withIndent('  ').convert(data);
}

String _exportFileName(String extension) {
  final now = DateTime.now();
  final stamp =
      '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-'
      '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
  return 'haypet-backup-$stamp.$extension';
}
