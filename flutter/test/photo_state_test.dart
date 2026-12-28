import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/utils/taxonomy_resolver.dart';
import 'package:shared_preferences/shared_preferences.dart';

PetPhoto photo(String id,
        {String pet = 'pet-a',
        String type = 'image',
        String? record,
        String? url,
        List<String> tags = const []}) =>
    PetPhoto(
      id: id,
      petId: pet,
      name: id,
      type: type,
      url: url ?? '/uploads/$id.png',
      tags: tags,
      source: record == null ? 'manual' : 'record',
      recordId: record,
      recordType: record == null ? null : 'weight',
      createdAt: DateTime(2026, 11, 3),
    );

class _Repository extends InMemoryPhotoRepository {
  final reads = <String, Completer<List<PetPhoto>>>{};
  bool failUpdate = false;
  bool canonicalRecord = false;
  Completer<void>? updateGate;
  int updateCount = 0;

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto item) =>
      super.createPhoto(
        petId,
        canonicalRecord && item.isRecordAttachment
            ? item.copyWith(
                id: 'canonical', isFavorite: false, tags: const ['weight'])
            : item,
      );

  @override
  Future<List<PetPhoto>> listPhotos(String petId) =>
      reads[petId]?.future ?? super.listPhotos(petId);

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) async {
    updateCount++;
    if (updateGate != null) await updateGate!.future;
    if (failUpdate) throw StateError('server-unavailable');
    return super.updatePhoto(petId, photo.copyWith(name: 'Canonical name'));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('album excludes audio while retaining the lesson media catalog', () {
    final state = PhotoState(photos: [
      photo('image'),
      photo('video', type: 'video'),
      photo('lesson', type: 'audio', tags: ['song'])
    ]);
    final taxonomy = TaxonomyResolver(defaultPetConfig);
    expect(state.photos, hasLength(3));
    expect(state.filteredPhotos(taxonomy).map((p) => p.id), ['image', 'video']);
    expect(state.totalCount, 2);
    expect(state.videoCount, 1);
    expect(
        state.tagsWithInfo(taxonomy).any((tag) => tag.name == 'song'), isFalse);
  });

  test(
      'period navigation advances whole quarters; latest ignores lessons and resets pagination',
      () async {
    final repository = _Repository();
    await repository.createPhoto(
        'pet-a', photo('old').copyWith(createdAt: DateTime(2025, 12, 1)));
    await repository.createPhoto(
        'pet-a', photo('recent').copyWith(createdAt: DateTime(2026, 2, 1)));
    await repository.createPhoto(
        'pet-a',
        photo('lesson', type: 'audio')
            .copyWith(createdAt: DateTime(2026, 7, 1)));
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(photoStateProvider.notifier);
    await notifier.load('pet-a');
    final initialDate = (
      container.read(photoStateProvider).currentYear,
      container.read(photoStateProvider).currentMonth
    );
    notifier.previousPeriod();
    expect((
      container.read(photoStateProvider).currentYear,
      container.read(photoStateProvider).currentMonth
    ), initialDate);
    notifier.goToLatest();
    PhotoState state() => container.read(photoStateProvider);
    expect((state().currentYear, state().currentMonth), (2026, 2));
    expect(state().timeScope, PhotoTimeScope.month);
    notifier.setTimeScope(PhotoTimeScope.quarter);
    notifier.loadMore();
    expect(state().displayCount, 60);
    notifier.previousPeriod();
    expect((state().currentYear, state().currentMonth), (2025, 11));
    expect(state().displayCount, 30);
    notifier.nextPeriod();
    expect((state().currentYear, state().currentMonth), (2026, 2));
  });

  test('photo JSON preserves punctuation inside legacy tag arrays', () {
    final item = photo('item');
    final parsed = PetPhoto.fromJson({
      ...item.toApiJson(),
      'id': item.id,
      'pet_id': item.petId,
      'created_at': item.createdAt.toIso8601String(),
      'tags': jsonEncode(['morning, evening', 'say "hello"', '记录'])
    });
    expect(parsed.tags, ['morning, evening', 'say "hello"', '记录']);
  });

  test('private IDs and legacy names resolve once, including disabled history',
      () {
    final tag = UserTag(
        id: 'private-id',
        userId: 'owner',
        scope: UserTagScope.photo,
        name: '学习记录',
        normalizedName: '学习记录',
        enabled: false,
        color: '#123456',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026));
    final resolver = TaxonomyResolver(defaultPetConfig, userTags: [tag]);
    final state = PhotoState(photos: [
      photo('one', tags: ['weight', '体重记录', 'private-id', '学习记录'])
    ]);
    final counts = {
      for (final tag in state.tagsWithInfo(resolver)) tag.name: tag
    };
    expect(counts['weight']!.count, 1);
    expect(counts['private-id']!.count, 1);
    expect(counts['private-id']!.label, '学习记录');
    expect(counts['private-id']!.color, 0xff123456);
    expect(resolver.isFixedPhotoTag('weight'), isTrue);
    expect(resolver.isFixedPhotoTag('private-id'), isFalse);
    expect(state.copyWith(searchQuery: '学习').filteredPhotos(resolver),
        hasLength(1));
    expect(state.copyWith(activeTags: ['学习记录']).filteredPhotos(resolver),
        hasLength(1));
  });

  test('a slower previous pet load cannot overwrite the new pet', () async {
    final repository = _Repository();
    repository.reads['pet-a'] = Completer();
    repository.reads['pet-b'] = Completer();
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(photoStateProvider.notifier);
    final old = notifier.load('pet-a');
    final current = notifier.load('pet-b');
    repository.reads['pet-b']!.complete([photo('b', pet: 'pet-b')]);
    await current;
    repository.reads['pet-a']!.complete([photo('a')]);
    await old;
    expect(container.read(photoStateProvider).petId, 'pet-b');
    expect(container.read(photoStateProvider).photos.single.id, 'b');
    await notifier.load(null);
    expect(container.read(photoStateProvider).petId, isNull);
    expect(container.read(photoStateProvider).photos, isEmpty);
  });

  test('realtime reload preserves current filters, view and pagination',
      () async {
    final repository = _Repository();
    await repository.createPhoto('pet-a', photo('item'));
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(photoStateProvider.notifier);
    await notifier.load('pet-a');
    notifier.setSearchQuery('item');
    notifier.setSourceFilter(PhotoSourceFilter.manual);
    notifier.setViewMode(PhotoViewMode.timeline);
    notifier.loadMore();
    expect(container.read(photoStateProvider).displayCount, 60);
    await notifier.load('pet-a', forceRefresh: true);
    final refreshed = container.read(photoStateProvider);
    expect(refreshed.displayCount, 60);
    expect(refreshed.searchQuery, 'item');
    expect(refreshed.sourceFilter, PhotoSourceFilter.manual);
    expect(refreshed.viewMode, PhotoViewMode.timeline);
    await notifier.load('pet-b', forceRefresh: true);
    expect(container.read(photoStateProvider).displayCount, 30);
    expect(container.read(photoStateProvider).searchQuery, isEmpty);
  });

  test('record projections replace changed URLs and remove deleted attachments',
      () async {
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(_Repository()),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(photoStateProvider.notifier);
    await notifier.load('pet-a');
    notifier.mergeRecordAttachments([photo('record-r-0', record: 'r')]);
    notifier.mergeRecordAttachments([
      photo('record-r-0', record: 'r', url: '/uploads/new.webm', type: 'video')
    ]);
    expect(container.read(photoStateProvider).photos.single.url,
        '/uploads/new.webm');
    notifier.mergeRecordAttachments([]);
    expect(container.read(photoStateProvider).photos, isEmpty);
  });

  test('persisted record media wins over the same temporary projection',
      () async {
    final repository = _Repository();
    await repository.createPhoto(
        'pet-a', photo('canonical', record: 'r', url: '/uploads/shared.png'));
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(photoStateProvider.notifier);
    await notifier.load('pet-a');
    notifier.mergeRecordAttachments(
        [photo('record-r-0', record: 'r', url: '/uploads/shared.png')]);
    expect(container.read(photoStateProvider).photos.map((p) => p.id),
        ['canonical']);
  });

  test('favorite preserves failed state and applies the actual returned media',
      () async {
    final repository = _Repository();
    await repository.createPhoto('pet-a', photo('item'));
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(photoStateProvider.notifier);
    await notifier.load('pet-a');
    repository.failUpdate = true;
    await expectLater(notifier.toggleFavorite(photo('item')), throwsStateError);
    expect(
        container.read(photoStateProvider).photos.single.isFavorite, isFalse);
    repository.failUpdate = false;
    await notifier.toggleFavorite(photo('item'));
    expect(container.read(photoStateProvider).photos.single.isFavorite, isTrue);
    expect(container.read(photoStateProvider).photos.single.name,
        'Canonical name');
  });

  test('first projected attachment mutation edits its canonical registration',
      () async {
    final repository = _Repository()..canonicalRecord = true;
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(photoStateProvider.notifier);
    await notifier.load('pet-a');
    final projection = photo('record-r-0', record: 'r', tags: ['weight']);
    notifier.mergeRecordAttachments([projection]);
    await notifier.toggleFavorite(projection);
    final stored = container.read(photoStateProvider).photos.single;
    expect(stored.id, 'canonical');
    expect(stored.isFavorite, isTrue);
    expect(repository.updateCount, 1);
  });

  test('old account mutation cannot overwrite the replacement photo notifier',
      () async {
    final repository = _Repository();
    await repository.createPhoto('pet-a', photo('old-account'));
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    final session = container.read(sessionProvider.notifier);
    await session.load();
    final notifier = container.read(photoStateProvider.notifier);
    await notifier.load('pet-a');
    repository.updateGate = Completer();
    final pending = notifier.toggleFavorite(photo('old-account'));
    await session.setToken('test-account-b');
    final replacement = container.read(photoStateProvider.notifier);
    expect(identical(replacement, notifier), isFalse);
    repository.updateGate!.complete();
    await pending;
    expect(container.read(photoStateProvider).photos, isEmpty);
  });

  test('fixed source aliases cannot be removed from a persisted photo',
      () async {
    final repository = _Repository();
    await repository.createPhoto('pet-a', photo('item', tags: ['weight']));
    final container = ProviderContainer(overrides: [
      photoRepositoryProvider.overrideWithValue(repository),
      photoTaxonomyProvider
          .overrideWithValue(TaxonomyResolver(defaultPetConfig)),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(photoStateProvider.notifier);
    await notifier.load('pet-a');
    await notifier.removeTag('item', '体重记录');
    expect(container.read(photoStateProvider).photos.single.tags, ['weight']);
    expect(repository.updateCount, 0);
  });

  test(
      'record display names and photo mutation timestamps use current semantics',
      () {
    final item = photo('item', record: 'r').copyWith(
      name: 'weight record',
      createdAt: DateTime.utc(2020),
    );
    expect(photoDisplayName(item, TaxonomyResolver(defaultPetConfig)), '体重记录');
    final before = DateTime.now().toUtc();
    final change = photoSyncChange(photo: item, action: 'update');
    expect(change.updatedAt.isBefore(before), isFalse);
    expect(photoSyncChange(photo: item, action: 'create').updatedAt,
        item.createdAt);
  });
}
