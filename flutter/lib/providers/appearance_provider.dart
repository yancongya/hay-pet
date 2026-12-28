import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/account_storage_scope.dart';
import '../theme/appearance.dart';
import 'account_storage_providers.dart';
import 'session_providers.dart';

/// Local UI-only preferences intentionally do not enter account settings,
/// sync, outbox, export or database schema. The same scoped storage boundary
/// as other client preferences is used; demo changes are memory-only.
class AppearanceNotifier extends StateNotifier<HayPetAppearance> {
  AppearanceNotifier(this._scope, {required bool demo})
      : _demo = demo,
        super(const HayPetAppearance()) {
    ready = _load();
  }

  final AccountStorageScope _scope;
  final bool _demo;
  late final Future<void> ready;
  Future<void> _operations = Future<void>.value();

  String get preferenceKey => _scope.preferenceKey('appearance.local.v1');
  bool get canEdit => _demo || _scope.isUsable;

  Future<void> _load() async {
    if (_demo || !_scope.isUsable) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final raw = prefs.getString(preferenceKey);
      if (raw == null) return;
      final value = jsonDecode(raw);
      if (value is Map<String, dynamic>) {
        state = HayPetAppearance.fromJson(value);
      }
    } catch (_) {
      // Invalid legacy local preferences must never block launch or account data.
      // Do not alter the stored value until the user makes an explicit change.
    }
  }

  Future<void> setStyle(HayPetNavStyle value) =>
      _save((current) => current.copyWith(style: value));
  Future<void> setLabels(HayPetNavLabels value) =>
      _save((current) => current.copyWith(
          labels: value == HayPetNavLabels.icons
              ? HayPetNavLabels.icons
              : HayPetNavLabels.all));
  Future<void> setCapsule(bool value) =>
      _save((current) => current.copyWith(selectedCapsule: value));
  Future<void> setAccent(HayPetAccent value) =>
      _save((current) => current.copyWith(accent: value));
  Future<void> setTabMotion(HayPetTabMotion value) =>
      _save((current) => current.copyWith(tabMotion: value));
  Future<void> setPredictiveBack(bool value) =>
      _save((current) => current.copyWith(predictiveBack: value));
  Future<void> reset() => _save((_) => const HayPetAppearance());

  Future<void> _save(HayPetAppearance Function(HayPetAppearance) transform) {
    final operation = _operations.then((_) async {
      await ready;
      if (!mounted || !canEdit) throw StateError('当前会话不可修改外观设置');
      final next = transform(state);
      if (next == state) return;
      if (!_demo) {
        final prefs = await SharedPreferences.getInstance();
        if (!mounted) throw StateError('登录账号已变更，请重试');
        final original = prefs.getString(preferenceKey);
        final saved =
            await prefs.setString(preferenceKey, jsonEncode(next.toJson()));
        if (!saved) {
          // SharedPreferences updates its cache before returning the write result.
          if (original == null) {
            await prefs.remove(preferenceKey);
          } else {
            await prefs.setString(preferenceKey, original);
          }
          throw StateError('本机外观设置保存失败');
        }
      }
      if (mounted) state = next;
    });
    _operations =
        operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }
}

final appearanceProvider =
    StateNotifierProvider<AppearanceNotifier, HayPetAppearance>((ref) {
  final scope = ref.watch(accountStorageScopeProvider);
  final demo = ref.watch(sessionProvider.select((session) => session.isDemo));
  return AppearanceNotifier(scope, demo: demo);
});
