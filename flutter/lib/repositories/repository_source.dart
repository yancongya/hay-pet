import '../providers/session_providers.dart';

enum RepositorySource { local, mock, remote }

RepositorySource repositorySourceForSession(SessionMode mode) {
  return switch (mode) {
    SessionMode.visitor => RepositorySource.local,
    SessionMode.demo => RepositorySource.mock,
    SessionMode.real => RepositorySource.remote,
  };
}
