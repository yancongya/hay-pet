import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/cloud_account_provider.dart';
import '../providers/session_providers.dart';

/// A capability report is not proof of full client/server compatibility.
/// Unknown or legacy responses must never block normal offline functionality.
class ServerCapabilities {
  const ServerCapabilities({
    required this.apiMajors,
    required this.settingsProtocolVersions,
    required this.builtinCatalogRevision,
    this.serverBuildVersion,
    this.minimumClientVersion,
    this.recommendedClientVersion,
  });

  final List<int> apiMajors;
  final List<int> settingsProtocolVersions;
  final int builtinCatalogRevision;
  final String? serverBuildVersion;
  final String? minimumClientVersion;
  final String? recommendedClientVersion;

  bool get speaksApiV1 => apiMajors.contains(1);

  factory ServerCapabilities.fromJson(Object? value) {
    if (value is! Map || value['schema_version'] != 1) {
      throw const FormatException('Unknown capabilities schema');
    }
    List<int> versions(Object? input) {
      if (input is! List ||
          input.isEmpty ||
          input.any((item) => item is! int || item < 1)) {
        throw const FormatException('Invalid protocol versions');
      }
      return List<int>.unmodifiable(input.cast<int>());
    }

    String? releaseVersion(Object? input) {
      if (input == null) return null;
      if (input is! String ||
          input.length > 80 ||
          !RegExp(r'^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$')
              .hasMatch(input)) {
        throw const FormatException('Invalid release version');
      }
      return input;
    }

    final catalog = value['builtin_catalog_revision'];
    if (catalog is! int || catalog < 1) {
      throw const FormatException('Invalid catalog revision');
    }
    return ServerCapabilities(
      apiMajors: versions(value['api_majors']),
      settingsProtocolVersions: versions(value['settings_protocol_versions']),
      builtinCatalogRevision: catalog,
      serverBuildVersion: releaseVersion(value['server_build_version']),
      minimumClientVersion: releaseVersion(value['minimum_client_version']),
      recommendedClientVersion:
          releaseVersion(value['recommended_client_version']),
    );
  }
}

final serverCapabilitiesProvider =
    FutureProvider.autoDispose<ServerCapabilities?>((ref) async {
  final session = ref.watch(sessionProvider);
  final account = ref.watch(cloudAccountProvider);
  if (!session.isReal || !account.isConnected) return null;
  final client = ref.watch(accountApiClientProvider);
  try {
    final response =
        await client.get('/capabilities').timeout(const Duration(seconds: 5));
    return ServerCapabilities.fromJson(response);
  } catch (_) {
    // Older Cloud installations may not implement this optional discovery
    // endpoint. Do not treat that as failed authentication or sync.
    return null;
  }
});
