import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/repositories/api_pet_config_repository.dart';
import 'package:haypet_mobile/repositories/pet_config_repository.dart';
import 'package:haypet_mobile/services/server_capabilities.dart';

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

    final client = ApiClient(
      baseUrl: apiBase,
      tokenProvider: () async => token,
    );
    final repository = ApiPetConfigRepository(client);
    final expectedServerBuild =
        Platform.environment['HAYPET_EXPECT_SERVER_BUILD'];
    if (expectedServerBuild != null) {
      final capabilities =
          ServerCapabilities.fromJson(await client.get('/capabilities'));
      expect(capabilities.serverBuildVersion, expectedServerBuild);
      expect(capabilities.speaksApiV1, isTrue);
      expect(capabilities.builtinCatalogRevision, 2);
      expect(capabilities.minimumClientVersion, isNull);
    }

    final loaded = await repository.loadConfigResult(forceRefresh: true);
    expect(loaded.source, PetConfigSource.backend);
    final config = loaded.config;

    expect(config.version, expectedVersion);
    final expectedCatalog = int.tryParse(
        Platform.environment['HAYPET_PET_CONFIG_CATALOG_REVISION'] ?? '');
    if (expectedCatalog != null) {
      expect(config.catalogRevision, expectedCatalog);
      expect(config.breeds.length, greaterThanOrEqualTo(45));
      expect(config.colors.length, greaterThanOrEqualTo(33));
      expect(config.breedById('布偶猫')?.id, 'ragdoll');
    }
    final expectedOverride = int.tryParse(
        Platform.environment['HAYPET_PET_CONFIG_ACCOUNT_OVERRIDE_VERSION'] ??
            '');
    if (expectedOverride != null) {
      expect(config.accountOverrideVersion, expectedOverride);
      if (expectedOverride > 0) {
        expect(
            config.avatarPresets.any((item) => item.name == '隔离私有头像'), isTrue);
      }
    }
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
