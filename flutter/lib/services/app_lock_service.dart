import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class BiometricGateway {
  Future<bool> isAvailable();
  Future<bool> authenticate(String reason);
}

class LocalAuthBiometricGateway implements BiometricGateway {
  LocalAuthBiometricGateway([LocalAuthentication? authentication])
      : _authentication = authentication ?? LocalAuthentication();

  final LocalAuthentication _authentication;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _authentication.isDeviceSupported() &&
          await _authentication.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _authentication.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}

class AppLockService {
  AppLockService({BiometricGateway? biometricGateway})
      : _biometricGateway = biometricGateway ?? LocalAuthBiometricGateway();

  static const _enabledKey = 'app_lock.biometric_enabled';
  static const _timeoutKey = 'app_lock.timeout_seconds';
  static const _backgroundAtKey = 'app_lock.background_at';

  final BiometricGateway _biometricGateway;

  Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_enabledKey) ?? false;

  Future<int> timeoutSeconds() async =>
      (await SharedPreferences.getInstance()).getInt(_timeoutKey) ?? 0;

  Future<bool> canEnable() => _biometricGateway.isAvailable();

  Future<bool> enable() async {
    if (!await canEnable()) return false;
    if (!await authenticate(reason: '验证身份以启用应用锁')) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, true);
    return true;
  }

  Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    await prefs.remove(_backgroundAtKey);
  }

  Future<void> setTimeoutSeconds(int seconds) async {
    await (await SharedPreferences.getInstance())
        .setInt(_timeoutKey, seconds.clamp(0, 3600));
  }

  Future<void> recordBackgroundAt([DateTime? now]) async {
    await (await SharedPreferences.getInstance()).setInt(
      _backgroundAtKey,
      (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }

  Future<bool> shouldLock([DateTime? now]) async {
    if (!await isEnabled()) return false;
    final prefs = await SharedPreferences.getInstance();
    final timestamp = prefs.getInt(_backgroundAtKey);
    if (timestamp == null) return false;
    final elapsed = (now ?? DateTime.now())
        .difference(DateTime.fromMillisecondsSinceEpoch(timestamp));
    return elapsed.inSeconds >= await timeoutSeconds();
  }

  Future<bool> authenticate({String reason = '验证身份以解锁 Hay!Pet'}) =>
      _biometricGateway.authenticate(reason);
}
