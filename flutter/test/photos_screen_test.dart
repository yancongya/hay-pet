import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Photos extends InMemoryPhotoRepository {
  bool failDelete = false;
  bool failUpdate = false;
  int deletes = 0;

  @override
  Future<void> deletePhoto(String petId, String photoId) async {
    deletes++;
    if (failDelete) throw StateError('offline');
    await super.deletePhoto(petId, photoId);
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) {
    if (failUpdate) throw StateError('offline');
    return super.updatePhoto(petId, photo);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final brightness in Brightness.values) {
    testWidgets(
        'album preview keeps dark controls and persists actions from $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(375, 882);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pets = InMemoryPetRepository();
      final pet = await pets.createPet(const PetDraft(name: 'Preview pet'));
      final photos = _Photos();
      final tags = InMemoryUserTagRepository();
      final privateTag = await tags.createTag(const UserTagDraft(
        scope: UserTagScope.photo,
        name: '学习记录',
      ));
      await photos.createPhoto(
          pet.id,
          PetPhoto(
            id: 'preview-photo',
            petId: pet.id,
            name: 'Preview photo',
            url:
                'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC',
            tags: const ['weight', 'preview'],
            createdAt: DateTime(2026, 11, 3),
          ));
      await tester.pumpWidget(ProviderScope(
        overrides: [
          petRepositoryProvider.overrideWithValue(pets),
          photoRepositoryProvider.overrideWithValue(photos),
          unifiedRecordsProvider.overrideWithValue(const []),
          userTagRepositoryProvider.overrideWithValue(tags),
        ],
        child: MaterialApp(
          theme: brightness == Brightness.light
              ? HayPetTheme.light
              : HayPetTheme.dark,
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const Scaffold(body: PhotosScreen()),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Preview photo'));
      await tester.tap(find.text('Preview photo'));
      await tester.pumpAndSettle();

      final chipContext = tester.element(find.byType(Chip).first);
      final previewTheme = Theme.of(chipContext);
      expect(previewTheme.brightness, Brightness.dark);
      expect(previewTheme.inputDecorationTheme.fillColor!.computeLuminance(),
          lessThan(0.15));
      expect(find.text('添加账号标签'), findsOneWidget);
      final fixedChip = tester.widget<Chip>(find.widgetWithText(Chip, '体重记录'));
      expect(fixedChip.onDeleted, isNull);

      photos.failUpdate = true;
      await tester.tap(find.byTooltip('收藏照片').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('收藏失败，请重试'), findsOneWidget);
      expect(find.byTooltip('收藏照片').hitTestable(), findsOneWidget);
      expect((await photos.listPhotos(pet.id)).single.isFavorite, isFalse);
      photos.failUpdate = false;
      await tester.tap(find.byTooltip('收藏照片').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byTooltip('取消收藏').hitTestable(), findsOneWidget);
      expect((await photos.listPhotos(pet.id)).single.isFavorite, isTrue);

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('学习记录').last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Chip, '学习记录'), findsOneWidget);
      expect((await photos.listPhotos(pet.id)).single.tags,
          contains(privateTag.id));
      await tester.tap(find.descendant(
        of: find.widgetWithText(Chip, '学习记录'),
        matching: find.byType(Icon),
      ));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Chip, '学习记录'), findsNothing);
      expect((await photos.listPhotos(pet.id)).single.tags,
          isNot(contains(privateTag.id)));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('关闭预览'));
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(find.byType(PhotosScreen))).brightness,
          brightness);
      expect(find.byType(Chip), findsNothing);

      await tester.tap(find.text('Preview photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('删除照片'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '取消'));
      await tester.pumpAndSettle();
      expect(photos.deletes, 0);
      expect(find.byTooltip('关闭预览'), findsOneWidget);

      photos.failDelete = true;
      await tester.tap(find.byTooltip('删除照片'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '删除'));
      await tester.pumpAndSettle();
      expect(find.text('删除失败，请重试'), findsOneWidget);
      expect(await photos.listPhotos(pet.id), hasLength(1));
      expect(find.byTooltip('关闭预览'), findsOneWidget);

      photos.failDelete = false;
      await tester.tap(find.byTooltip('删除照片'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '删除'));
      await tester.pumpAndSettle();
      expect(await photos.listPhotos(pet.id), isEmpty);
      expect(find.byTooltip('关闭预览'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
