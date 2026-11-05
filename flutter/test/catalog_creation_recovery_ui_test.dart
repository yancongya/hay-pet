import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/screens/online_lessons/online_lessons_screen.dart';
import 'package:haypet_mobile/screens/pet_profile/pet_profile_screen.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _petDraft = PetDraft(name: 'Saved pet');
const _tagDraft = UserTagDraft(scope: UserTagScope.photo, name: 'Saved tag');
final _rejection = ApiException(statusCode: 403, message: 'Forbidden');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final previous = WidgetController.hitTestWarningShouldBeFatal;
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = previous);
  });

  test('pet recovery retains the committed ID already seen by a refresh',
      () async {
    final repository = _Pets()..gate = Completer<void>();
    final notifier = PetNotifier(repository);
    addTearDown(notifier.dispose);
    var state = const PetState();
    notifier.addListener((value) => state = value);
    await notifier.loadPets();

    final writing = notifier.addPet(_petDraft);
    await repository.saved.future;
    await notifier.loadPets();
    final id = state.pets.single.id;
    repository.gate!.complete();
    await writing;

    expect(repository.creates, 1);
    expect(state.pets.single.id, id);
    expect(state.activePetId, id);
    expect(state.loading, isFalse);
    expect(state.error, SavedRecordCreation.warning);
    expect((await repository.listPets()).single.id, id);
    await notifier.loadPets();
    expect(state.pets.single.id, id);
    expect(state.error, isNull);
  });

  test('tag recovery returns the committed ID without duplicating a loaded row',
      () async {
    final repository = _Tags()..gate = Completer<void>();
    final notifier = UserTagNotifier(repository);
    addTearDown(notifier.dispose);
    await notifier.load();

    final writing = notifier.create(_tagDraft);
    await repository.saved.future;
    await notifier.load();
    final id = notifier.state.value!.single.id;
    repository.gate!.complete();
    final tag = await writing;

    expect(repository.creates, 1);
    expect(tag.id, id);
    expect(notifier.state.value!.single.id, id);
    expect(notifier.mutationWarning, SavedRecordCreation.warning);
    expect((await repository.listTags()).single.id, id);
    await notifier.update(
        id, const UserTagDraft(scope: UserTagScope.photo, name: 'Renamed'));
    expect(notifier.state.value!.single.name, 'Renamed');
    expect(notifier.mutationWarning, isNull);
  });

  for (final failure in [false, true]) {
    test(
        'late loads cannot erase recovered catalogs or warnings, failure=$failure',
        () async {
      final pets = _Pets();
      final tags = _Tags();
      final petNotifier = PetNotifier(pets);
      final tagNotifier = UserTagNotifier(tags);
      addTearDown(petNotifier.dispose);
      addTearDown(tagNotifier.dispose);
      var petState = const PetState();
      petNotifier.addListener((value) => petState = value);
      await petNotifier.loadPets();
      await tagNotifier.load();
      final petRead = Completer<List<Pet>>();
      final tagRead = Completer<List<UserTag>>();
      pets.listReply = () => petRead.future;
      tags.listReply = () => tagRead.future;
      final petLoading = petNotifier.loadPets();
      final tagLoading = tagNotifier.load();

      await petNotifier.addPet(_petDraft);
      final tag = await tagNotifier.create(_tagDraft);
      if (failure) {
        petRead.completeError(StateError('stale read'));
        tagRead.completeError(StateError('stale read'));
      } else {
        petRead.complete([]);
        tagRead.complete([]);
      }
      await petLoading;
      await tagLoading;
      expect(petState.pets.single.name, _petDraft.name);
      expect(petState.error, SavedRecordCreation.warning);
      expect(tagNotifier.state.value!.single.id, tag.id);
      expect(tagNotifier.mutationWarning, SavedRecordCreation.warning);
      expect(pets.creates, 1);
      expect(tags.creates, 1);
    });
  }

  test('pre-commit rejection remains a failure and keeps existing catalogs',
      () async {
    final pets = _Pets()..recover = false;
    final tags = _Tags()..recover = false;
    final existingPet = await pets.createPet(_petDraft);
    final existingTag = await tags.createTag(_tagDraft);
    final petNotifier = PetNotifier(pets);
    final tagNotifier = UserTagNotifier(tags);
    addTearDown(petNotifier.dispose);
    addTearDown(tagNotifier.dispose);
    var petState = const PetState();
    petNotifier.addListener((value) => petState = value);
    await petNotifier.loadPets();
    await tagNotifier.load();
    pets.createError = _rejection;
    tags.createError = _rejection;

    await expectLater(petNotifier.addPet(_petDraft), throwsA(same(_rejection)));
    await expectLater(tagNotifier.create(_tagDraft), throwsA(same(_rejection)));
    expect(petState.pets.single.id, existingPet.id);
    expect(tagNotifier.state.value!.single.id, existingTag.id);
    expect(tagNotifier.mutationWarning, isNull);
  });

  for (final recover in [false, true]) {
    test(
        'late session completion never publishes old catalogs, recover=$recover',
        () async {
      final oldPets = _Pets()
        ..recover = recover
        ..gate = Completer<void>();
      final oldTags = _Tags()
        ..recover = recover
        ..gate = Completer<void>();
      final newPets = _Pets();
      final newTags = _Tags();
      final container = ProviderContainer(overrides: [
        petRepositoryProvider.overrideWith((ref) =>
            ref.watch(sessionProvider).token == 'account-b'
                ? newPets
                : oldPets),
        userTagRepositoryProvider.overrideWith((ref) =>
            ref.watch(sessionProvider).token == 'account-b'
                ? newTags
                : oldTags),
      ]);
      addTearDown(container.dispose);
      final session = container.read(sessionProvider.notifier);
      await session.setToken('account-a', verifiedUserId: 'a');
      final petNotifier = container.read(petStateProvider.notifier);
      final tagNotifier = container.read(userTagsProvider.notifier);
      await petNotifier.loadPets();
      await tagNotifier.load();
      final petWrite = petNotifier.addPet(_petDraft);
      final tagWrite = tagNotifier.create(_tagDraft);
      final tagRejected = expectLater(tagWrite, throwsStateError);
      await oldPets.saved.future;
      await oldTags.saved.future;

      await session.setToken('account-b', verifiedUserId: 'b');
      await container.read(petStateProvider.notifier).loadPets();
      await container.read(userTagsProvider.notifier).load();
      oldPets.gate!.complete();
      oldTags.gate!.complete();
      await petWrite;
      await tagRejected;

      expect(container.read(petStateProvider).pets, isEmpty);
      expect(container.read(petStateProvider).error, isNull);
      expect(container.read(userTagsProvider).value, isEmpty);
      expect(container.read(userTagsProvider.notifier).mutationWarning, isNull);
      expect(await oldPets.listPets(), hasLength(1));
      expect(await oldTags.listTags(), hasLength(1));
      expect(oldPets.creates, 1);
      expect(oldTags.creates, 1);
      expect(newPets.creates, 0);
      expect(newTags.creates, 0);
    });
  }

  testWidgets(
      'pet form recovers once, blocks double submit and closes with warning',
      (tester) async {
    final pets = _Pets()..gate = Completer<void>();
    final container =
        await _pumpScreen(tester, const PetProfileScreen(), pets: pets);
    await _openPetForm(tester);
    await tester.enterText(_field('名字'), _petDraft.name);
    final save = find.widgetWithText(ElevatedButton, '保存');
    await tester.ensureVisible(save);
    final submit = tester.widget<ElevatedButton>(save).onPressed!;
    submit();
    submit();
    await tester.pump();
    expect(pets.creates, 1);
    expect(tester.widget<ElevatedButton>(save).onPressed, isNull);

    pets.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text(SavedRecordCreation.warning), findsOneWidget);
    expect(container.read(petStateProvider).pets, hasLength(1));
    expect(await pets.listPets(), hasLength(1));
    expect(pets.creates, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'pet create rejection preserves input and allows a successful retry',
      (tester) async {
    final pets = _Pets()
      ..createError = _rejection
      ..recover = false;
    await _pumpScreen(tester, const PetProfileScreen(), pets: pets);
    await _openPetForm(tester);
    await tester.enterText(_field('名字'), _petDraft.name);
    final save = find.widgetWithText(ElevatedButton, '保存');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('当前账号没有执行此操作的权限'), findsOneWidget);
    expect(tester.widget<TextField>(_field('名字')).controller!.text,
        _petDraft.name);
    expect(tester.widget<ElevatedButton>(save).onPressed, isNotNull);
    expect(await pets.listPets(), isEmpty);

    pets.createError = null;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect((await pets.listPets()).single.name, _petDraft.name);
    expect(pets.creates, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pet inline edit rejection keeps its editor and can retry',
      (tester) async {
    final pets = _Pets()..recover = false;
    await pets.createPet(_petDraft);
    await _pumpScreen(tester, const PetProfileScreen(), pets: pets);
    final edit = find.byKey(const ValueKey('profile-edit-name'));
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Renamed pet');
    pets.updateError = _rejection;
    final save = find.byIcon(Icons.check);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('当前账号没有执行此操作的权限'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Renamed pet');
    expect((await pets.listPets()).single.name, _petDraft.name);

    pets.updateError = null;
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect((await pets.listPets()).single.name, 'Renamed pet');
    expect(tester.takeException(), isNull);
  });

  for (final scope in [UserTagScope.photo, UserTagScope.onlineLesson]) {
    testWidgets(
        '$scope tag creation recovers once and clears input with warning',
        (tester) async {
      final tags = _Tags()..gate = Completer<void>();
      final container = await _pumpTagManager(tester, scope, tags);
      final input = _tagInput(scope);
      await tester.enterText(input, _tagDraft.name);
      final add = find.widgetWithText(FilledButton, '添加');
      final submit = tester.widget<FilledButton>(add).onPressed!;
      submit();
      submit();
      await tester.pump();
      expect(tags.creates, 1);
      expect(tester.widget<FilledButton>(add).onPressed, isNull);

      tags.gate!.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(find.text(SavedRecordCreation.warning), findsOneWidget);
      expect(container.read(userTagsProvider).value!.single.scope, scope);
      expect((await tags.listTags()).single.id,
          container.read(userTagsProvider).value!.single.id);
      expect(tags.creates, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '$scope tag rejection keeps input; retry and deletion remain usable',
        (tester) async {
      final tags = _Tags()
        ..recover = false
        ..createError = _rejection;
      await _pumpTagManager(tester, scope, tags);
      final input = _tagInput(scope);
      final add = find.widgetWithText(FilledButton, '添加');
      await tester.enterText(input, _tagDraft.name);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text('当前账号没有执行此操作的权限'), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, _tagDraft.name);
      expect(tester.widget<FilledButton>(add).onPressed, isNotNull);
      expect(await tags.listTags(), isEmpty);

      tags.createError = null;
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(await tags.listTags(), hasLength(1));
      _clearSnackBars(tester);
      await tester.pumpAndSettle();
      tags.deleteError = _rejection;
      final delete = find.byIcon(Icons.delete_outline).last;
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(find.text('当前账号没有执行此操作的权限'), findsOneWidget);
      expect(await tags.listTags(), hasLength(1));
      tags.deleteError = null;
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(await tags.listTags(), isEmpty);
      expect(tags.creates, 2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'lesson tag rename rejection keeps the dialog available for retry',
      (tester) async {
    final tags = _Tags()..recover = false;
    await tags.createTag(const UserTagDraft(
        scope: UserTagScope.onlineLesson, name: 'Original lesson tag'));
    await _pumpTagManager(tester, UserTagScope.onlineLesson, tags);
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    final input = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(input, 'Renamed lesson tag');
    tags.updateError = _rejection;
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(find.text('当前账号没有执行此操作的权限'), findsOneWidget);
    expect(
        tester.widget<TextField>(input).controller!.text, 'Renamed lesson tag');
    expect((await tags.listTags()).single.name, 'Original lesson tag');

    tags.updateError = null;
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect((await tags.listTags()).single.name, 'Renamed lesson tag');
    expect(tester.takeException(), isNull);
  });
}

Finder _field(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label);

Finder _tagInput(UserTagScope scope) =>
    _field(scope == UserTagScope.photo ? '新增标签' : '新标签名称');

Future<void> _openPetForm(WidgetTester tester) async {
  await tester.tap(find.text('添加宠物'));
  await tester.pumpAndSettle();
}

void _clearSnackBars(WidgetTester tester) {
  ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
      .clearSnackBars();
}

Future<ProviderContainer> _pumpTagManager(
  WidgetTester tester,
  UserTagScope scope,
  _Tags tags,
) async {
  final pets = InMemoryPetRepository();
  await pets.createPet(_petDraft);
  final container = await _pumpScreen(
      tester,
      scope == UserTagScope.photo
          ? const PhotosScreen()
          : const OnlineLessonsScreen(),
      pets: pets,
      tags: tags);
  await tester.tap(
      scope == UserTagScope.photo ? find.byTooltip('管理标签') : find.text('管理'));
  await tester.pumpAndSettle();
  return container;
}

Future<ProviderContainer> _pumpScreen(
  WidgetTester tester,
  Widget screen, {
  required InMemoryPetRepository pets,
  _Tags? tags,
}) async {
  await tester.binding.setSurfaceSize(const Size(428, 882));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    overrides: [
      petRepositoryProvider.overrideWithValue(pets),
      userTagRepositoryProvider.overrideWithValue(tags ?? _Tags()),
      photoRepositoryProvider.overrideWithValue(InMemoryPhotoRepository()),
      eventRepositoryProvider.overrideWithValue(InMemoryEventRepository()),
      unifiedRecordsProvider.overrideWithValue(const []),
    ],
    child: MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: screen is PetProfileScreen ? screen : Scaffold(body: screen),
    ),
  ));
  await tester.pumpAndSettle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
  return ProviderScope.containerOf(
      tester.element(find.byType(screen.runtimeType)));
}

// Simulate the repository boundary only; native durability is tested separately.
class _Pets extends InMemoryPetRepository {
  int creates = 0;
  bool recover = true;
  Object? createError;
  Object? updateError;
  Completer<void>? gate;
  final saved = Completer<void>();
  Future<List<Pet>> Function()? listReply;

  @override
  Future<List<Pet>> listPets() => listReply?.call() ?? super.listPets();

  @override
  Future<Pet> createPet(PetDraft draft) async {
    creates++;
    if (createError case final error?) throw error;
    final pet = await super.createPet(draft);
    if (!saved.isCompleted) saved.complete();
    await gate?.future;
    if (recover) {
      throw SavedRecordCreation<Pet>(pet, StateError('receipt failed'));
    }
    return pet;
  }

  @override
  Future<Pet> updatePet(String id, PetDraft draft) {
    if (updateError case final error?) return Future.error(error);
    return super.updatePet(id, draft);
  }
}

class _Tags extends InMemoryUserTagRepository {
  int creates = 0;
  bool recover = true;
  Object? createError;
  Object? updateError;
  Object? deleteError;
  Completer<void>? gate;
  final saved = Completer<void>();
  Future<List<UserTag>> Function()? listReply;

  @override
  Future<List<UserTag>> listTags(
          {UserTagScope? scope, bool includeDeleted = false}) =>
      listReply?.call() ??
      super.listTags(scope: scope, includeDeleted: includeDeleted);

  @override
  Future<UserTag> createTag(UserTagDraft draft) async {
    creates++;
    if (createError case final error?) throw error;
    final tag = await super.createTag(draft);
    if (!saved.isCompleted) saved.complete();
    await gate?.future;
    if (recover) {
      throw SavedRecordCreation<UserTag>(tag, StateError('receipt failed'));
    }
    return tag;
  }

  @override
  Future<UserTag> updateTag(String id, UserTagDraft draft) {
    if (updateError case final error?) return Future.error(error);
    return super.updateTag(id, draft);
  }

  @override
  Future<void> deleteTag(String id) {
    if (deleteError case final error?) return Future.error(error);
    return super.deleteTag(id);
  }
}
