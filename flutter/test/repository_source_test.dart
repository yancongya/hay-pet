import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/repository_source.dart';

void main() {
  test('repositorySourceForSession maps visitor to local', () {
    expect(
      repositorySourceForSession(SessionMode.visitor),
      RepositorySource.local,
    );
  });

  test('repositorySourceForSession maps demo to mock', () {
    expect(
      repositorySourceForSession(SessionMode.demo),
      RepositorySource.mock,
    );
  });

  test('repositorySourceForSession maps real to remote', () {
    expect(
      repositorySourceForSession(SessionMode.real),
      RepositorySource.remote,
    );
  });
}
