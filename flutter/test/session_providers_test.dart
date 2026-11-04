import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('obsolete login is rejected even after returning to the same token',
      () async {
    SharedPreferences.setMockInitialValues({'access_token': 'old-token'});
    final notifier = SessionNotifier();
    addTearDown(notifier.dispose);
    await notifier.load();
    final original = notifier.state;
    await notifier.logout();
    await notifier.setToken('old-token');
    expect(
      await notifier.setToken('late-token', expectedSession: original),
      isFalse,
    );
    expect(notifier.state.token, 'old-token');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('access_token'), 'old-token');
  });

  test('latest session mutation wins over pending load and token changes',
      () async {
    SharedPreferences.setMockInitialValues({'access_token': 'old-token'});
    final notifier = SessionNotifier();
    addTearDown(notifier.dispose);
    final first = notifier.setToken('first-token');
    final second = notifier.setToken('second-token');
    expect(await first, isFalse);
    expect(await second, isTrue);
    expect(notifier.state.token, 'second-token');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('access_token'), 'second-token');
  });

  test('sessionModeForToken maps empty tokens without preview flag', () {
    const expected =
        demoPreviewEnabled ? SessionMode.demo : SessionMode.visitor;
    expect(sessionModeForToken(null), expected);
    expect(sessionModeForToken(''), expected);
  });

  test('sessionModeForToken maps demo tokens to demo', () {
    expect(sessionModeForToken('demo-token'), SessionMode.demo);
    expect(sessionModeForToken('dev-mock-local'), SessionMode.demo);
  });

  test('sessionModeForToken maps real tokens to real', () {
    expect(sessionModeForToken('access-token'), SessionMode.real);
  });
}
