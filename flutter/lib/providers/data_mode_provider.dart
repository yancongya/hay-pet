import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/repository_source.dart';
import 'session_providers.dart';

class DataModeInfo {
  const DataModeInfo({
    required this.sessionMode,
    required this.repositorySource,
    required this.storageLabel,
    required this.displayLabel,
    required this.description,
    required this.isPersistent,
  });

  final SessionMode sessionMode;
  final RepositorySource repositorySource;
  final String storageLabel;
  final String displayLabel;
  final String description;
  final bool isPersistent;

  bool get isVisitor => sessionMode == SessionMode.visitor;
  bool get isDemo => sessionMode == SessionMode.demo;
  bool get isReal => sessionMode == SessionMode.real;
}

final dataModeProvider = Provider<DataModeInfo>((ref) {
  final session = ref.watch(sessionProvider);
  final source = repositorySourceForSession(session.mode);

  return switch (session.mode) {
    SessionMode.demo => const DataModeInfo(
        sessionMode: SessionMode.demo,
        repositorySource: RepositorySource.mock,
        storageLabel: 'mock',
        displayLabel: '\u6f14\u793a\u6a21\u5f0f',
        description:
            '\u6b63\u5728\u4f7f\u7528\u6f14\u793a\u6570\u636e\uff0c\u9002\u5408\u89c6\u89c9\u9a8c\u6536\u3002',
        isPersistent: false,
      ),
    SessionMode.real => const DataModeInfo(
        sessionMode: SessionMode.real,
        repositorySource: RepositorySource.remote,
        storageLabel: 'api',
        displayLabel: '\u767b\u5f55\u8d26\u53f7',
        description:
            '\u6b63\u5728\u4f7f\u7528\u540e\u7aef API \u6570\u636e\u3002',
        isPersistent: true,
      ),
    SessionMode.visitor => DataModeInfo(
        sessionMode: SessionMode.visitor,
        repositorySource: source,
        storageLabel: kIsWeb ? 'memory' : 'drift',
        displayLabel: '\u8bbf\u5ba2\u6a21\u5f0f',
        description: kIsWeb
            ? '\u5f53\u524d Web \u8bbf\u5ba2\u6570\u636e\u4ec5\u4fdd\u5b58\u5728\u672c\u6b21\u4f1a\u8bdd\uff0c\u5237\u65b0\u540e\u4f1a\u6e05\u7a7a\u3002'
            : '\u5f53\u524d\u8bbf\u5ba2\u6570\u636e\u4fdd\u5b58\u5728\u672c\u5730\u8bbe\u5907\u3002',
        isPersistent: !kIsWeb,
      ),
  };
});
