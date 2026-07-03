import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/session_providers.dart';

void main() {
  test('sessionModeForToken maps empty tokens without preview flag', () {
    final expected =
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
