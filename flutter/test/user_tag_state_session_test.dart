import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';

const _draft = UserTagDraft(scope: UserTagScope.event, name: 'Updated');
UserTag _tag(String name) => UserTag(
      id: 'tag-1',
      userId: 'account-a',
      scope: UserTagScope.event,
      name: name,
      normalizedName: name.toLowerCase(),
      createdAt: DateTime.utc(2026, 11, 5),
      updatedAt: DateTime.utc(2026, 11, 5),
    );

void main() {
  for (final failure in [false, true]) {
    test('disposed notifier ignores late load, failure=$failure', () async {
      final repository = _Repository();
      final notifier = UserTagNotifier(repository);
      final loading = notifier.load();
      notifier.dispose();
      if (failure) {
        repository.reads.single.completeError(StateError('Offline'));
      } else {
        repository.reads.single.complete([_tag('Old')]);
      }
      await loading;
    });
  }

  test('out-of-order loads cannot restore the older list', () async {
    final repository = _Repository();
    final notifier = UserTagNotifier(repository);
    addTearDown(notifier.dispose);
    final first = notifier.load();
    final second = notifier.load();
    repository.reads.last.complete([_tag('New')]);
    await second;
    repository.reads.first.complete([_tag('Old')]);
    await first;
    expect(notifier.state.value!.single.name, 'New');
  });

  for (final operation in ['create', 'update', 'delete']) {
    test('old load cannot undo a completed $operation', () async {
      final repository = _Repository();
      final notifier = UserTagNotifier(repository);
      addTearDown(notifier.dispose);
      final loading = notifier.load();
      await _mutate(notifier, operation);
      repository.reads.single.complete([_tag('Old')]);
      await loading;
      expect(notifier.state.value!.map((tag) => tag.name).toList(),
          operation == 'delete' ? isEmpty : ['Updated']);
    });

    test('disposed notifier rejects late $operation success', () async {
      final repository = _Repository()..writeGate = Completer<void>();
      final notifier = UserTagNotifier(repository);
      final writing = _mutate(notifier, operation);
      final rejected = expectLater(writing, throwsStateError);
      notifier.dispose();
      repository.writeGate!.complete();
      await rejected;
    });
  }
}

Future<void> _mutate(UserTagNotifier notifier, String operation) async {
  switch (operation) {
    case 'create':
      await notifier.create(_draft);
    case 'update':
      await notifier.update('tag-1', _draft);
    case 'delete':
      await notifier.delete('tag-1');
  }
}

class _Repository extends InMemoryUserTagRepository {
  final reads = <Completer<List<UserTag>>>[];
  Completer<void>? writeGate;

  @override
  Future<List<UserTag>> listTags(
      {UserTagScope? scope, bool includeDeleted = false}) {
    final result = Completer<List<UserTag>>();
    reads.add(result);
    return result.future;
  }

  @override
  Future<UserTag> createTag(UserTagDraft draft) async {
    await writeGate?.future;
    return _tag(draft.name);
  }

  @override
  Future<UserTag> updateTag(String id, UserTagDraft draft) => createTag(draft);

  @override
  Future<void> deleteTag(String id) async => await writeGate?.future;
}
