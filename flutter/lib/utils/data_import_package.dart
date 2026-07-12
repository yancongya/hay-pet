import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

class DataImportPackage {
  const DataImportPackage({
    required this.schema,
    required this.sourceName,
    required this.pets,
    required this.weights,
    required this.expenses,
    required this.events,
    required this.attachments,
    required this.archiveEntryCount,
    required this.rawBytes,
  });

  final String schema;
  final String sourceName;
  final List<Map<String, dynamic>> pets;
  final List<Map<String, dynamic>> weights;
  final List<Map<String, dynamic>> expenses;
  final List<Map<String, dynamic>> events;
  final List<Map<String, dynamic>> attachments;
  final int archiveEntryCount;
  final Uint8List rawBytes;

  int get recordCount => weights.length + expenses.length + events.length;

  String get summaryText {
    final suffix = archiveEntryCount > 0 ? ' · ZIP $archiveEntryCount 项' : '';
    return '$schema · 宠物 ${pets.length} · 体重 ${weights.length} · 花费 ${expenses.length} · 事件 ${events.length} · 附件 ${attachments.length}$suffix';
  }
}

DataImportPackage parseDataImportPackage(String fileName, Uint8List bytes) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.zip')) {
    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? dataFile;
    for (final file in archive.files) {
      if (file.name == 'haypet-data.json') {
        dataFile = file;
        break;
      }
    }
    if (dataFile == null) {
      throw const FormatException('ZIP 中缺少 haypet-data.json');
    }
    final content = utf8.decode(dataFile.content as List<int>);
    return _parseJson(
      fileName: fileName,
      text: content,
      archiveEntryCount: archive.files.length,
      rawBytes: bytes,
    );
  }
  return _parseJson(
    fileName: fileName,
    text: utf8.decode(bytes),
    archiveEntryCount: 0,
    rawBytes: bytes,
  );
}

DataImportPackage _parseJson({
  required String fileName,
  required String text,
  required int archiveEntryCount,
  required Uint8List rawBytes,
}) {
  final decoded = jsonDecode(text);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('不是有效的 Hay!Pet 导出对象');
  }
  return DataImportPackage(
    schema: decoded['schema']?.toString() ?? '未知 schema',
    sourceName: fileName,
    pets: _mapList(decoded['pets']),
    weights: _mapList(decoded['weights']),
    expenses: _mapList(decoded['expenses']),
    events: _mapList(decoded['events']),
    attachments: _mapList(decoded['attachments']),
    archiveEntryCount: archiveEntryCount,
    rawBytes: rawBytes,
  );
}

List<Map<String, dynamic>> _mapList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map<String, dynamic>) item,
  ];
}
