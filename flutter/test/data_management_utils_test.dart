import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/utils/data_import_package.dart';
import 'package:haypet_mobile/utils/media_size.dart';

void main() {
  test('parseDataImportPackage reads HayPet JSON export counts', () {
    final bytes = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'schema': 'haypet.flutter.export.v1',
          'pets': [
            {'id': 'pet-1'},
          ],
          'weights': [
            {'id': 'weight-1'},
          ],
          'expenses': [
            {'id': 'expense-1'},
          ],
          'events': [
            {'id': 'event-1'},
          ],
          'attachments': [
            {'path': 'data:image/png;base64,AA=='},
          ],
        }),
      ),
    );

    final package = parseDataImportPackage('haypet.json', bytes);

    expect(package.schema, 'haypet.flutter.export.v1');
    expect(package.pets, hasLength(1));
    expect(package.recordCount, 3);
    expect(package.attachments, hasLength(1));
  });

  test('parseDataImportPackage reads haypet-data.json from zip', () {
    final data = utf8.encode(
      jsonEncode({
        'schema': 'haypet.flutter.export.v1',
        'pets': [],
        'weights': [],
        'expenses': [],
        'events': [],
        'attachments': [],
      }),
    );
    final archive = Archive()
      ..addFile(ArchiveFile('haypet-data.json', data.length, data));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive)!);

    final package = parseDataImportPackage('haypet.zip', bytes);

    expect(package.archiveEntryCount, 1);
    expect(package.summaryText, contains('ZIP 1 项'));
  });

  test('mediaSizeBytes calculates data uri byte length', () async {
    final size = await mediaSizeBytes('data:text/plain;base64,aGF5cGV0');

    expect(size, 6);
  });
}
