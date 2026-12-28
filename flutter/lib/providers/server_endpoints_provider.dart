import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/server_endpoint_store.dart';

/// Main loads the persisted list before building account-scoped providers.
final initialServerEndpointsProvider =
    Provider<ServerEndpointSettings>((ref) => const ServerEndpointSettings());

class ServerEndpointsNotifier extends StateNotifier<ServerEndpointSettings> {
  ServerEndpointsNotifier(super.initial);
  bool _changing = false;

  Future<bool> select(String? address,
      {required Future<bool> Function() signOut}) {
    return _apply(
      state.select(address, allowLocalHttp: !kReleaseMode),
      signOut,
    );
  }

  Future<bool> remove(String address,
      {required Future<bool> Function() signOut}) {
    return _apply(state.remove(address), signOut);
  }

  Future<bool> _apply(
      ServerEndpointSettings next, Future<bool> Function() signOut) async {
    if (_changing || !mounted) return false;
    _changing = true;
    try {
      if (next.active != state.active && !await signOut()) return false;
      if (!mounted) return false;
      await const ServerEndpointStore().save(next);
      if (!mounted) return false;
      state = next;
      return true;
    } finally {
      _changing = false;
    }
  }
}

final serverEndpointsProvider =
    StateNotifierProvider<ServerEndpointsNotifier, ServerEndpointSettings>(
        (ref) =>
            ServerEndpointsNotifier(ref.watch(initialServerEndpointsProvider)));
