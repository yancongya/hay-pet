import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/repositories/api_pet_config_repository.dart';

void main() {
  test('real account can pull latest backend pet config version', () async {
    final apiBase = Platform.environment['HAYPET_PET_CONFIG_API_BASE'];
    final token = Platform.environment['HAYPET_PET_CONFIG_TOKEN'];
    final expectedVersion =
        int.tryParse(Platform.environment['HAYPET_PET_CONFIG_VERSION'] ?? '');

    if (apiBase == null ||
        apiBase.isEmpty ||
        token == null ||
        token.isEmpty ||
        expectedVersion == null) {
      markTestSkipped(
        'Set HAYPET_PET_CONFIG_API_BASE, HAYPET_PET_CONFIG_TOKEN and '
        'HAYPET_PET_CONFIG_VERSION to run real account smoke.',
      );
      return;
    }

    final repository = ApiPetConfigRepository(
      ApiClient(
        baseUrl: apiBase,
        tokenProvider: () async => token,
      ),
    );

    final config = await repository.loadConfig(forceRefresh: true);

    expect(config.version, expectedVersion);
    expect(config.typeById('tester')?.label, '测试宠物');
    expect(config.breedById('tester_breed')?.type, 'tester');
    expect(
      config.avatarPresets.any(
        (item) =>
            item.id == 'tester-avatar' &&
            item.asset == '/defaults/bird-avatar-green.svg',
      ),
      isTrue,
    );
  });
}
