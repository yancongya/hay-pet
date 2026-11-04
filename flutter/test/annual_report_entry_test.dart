import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';

void main() {
  testWidgets('annual report entry asks for year before generating',
      (tester) async {
    tester.view.physicalSize = const Size(428, 882);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petRepositoryProvider.overrideWithValue(
            InMemoryPetRepository(seedMock: true),
          ),
          weightRepositoryProvider.overrideWithValue(
            InMemoryWeightRepository(seedMock: true),
          ),
          expenseRepositoryProvider.overrideWithValue(
            InMemoryExpenseRepository(seedMock: true),
          ),
          eventRepositoryProvider.overrideWithValue(
            InMemoryEventRepository(seedMock: true),
          ),
          photoRepositoryProvider.overrideWithValue(
            InMemoryPhotoRepository(),
          ),
        ],
        child: const MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: HomeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));

    await tester.tap(find.byIcon(Icons.auto_awesome));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('生成年度报告'), findsOneWidget);
    expect(find.text('2026 年度小传'), findsOneWidget);
    expect(find.text('口粮补给官'), findsNothing);

    await tester.ensureVisible(find.text('2026 年度小传'));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(
      find.ancestor(
        of: find.text('2026 年度小传'),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.textContaining('成长小传'), findsWidgets);
    expect(find.text('年度回顾'), findsOneWidget);
    expect(find.text('生成年度海报'), findsNothing);

    for (var i = 0; i < 7; i++) {
      await tester.fling(find.byType(PageView), const Offset(0, -620), 1200);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
    }

    expect(find.text('年度称号'), findsOneWidget);
    expect(find.text('生成年度海报'), findsWidgets);

    await tester.tap(find.byIcon(Icons.ios_share));
    await tester.pump(const Duration(milliseconds: 4200));

    expect(find.text('下载图片'), findsOneWidget);
  });

  testWidgets('annual report waits for photos before listing photo-only years',
      (tester) async {
    tester.view.physicalSize = const Size(428, 882);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final photos = Completer<List<PetPhoto>>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petRepositoryProvider.overrideWithValue(
            InMemoryPetRepository(seedMock: true),
          ),
          weightRepositoryProvider.overrideWithValue(
            InMemoryWeightRepository(),
          ),
          expenseRepositoryProvider.overrideWithValue(
            InMemoryExpenseRepository(),
          ),
          eventRepositoryProvider.overrideWithValue(
            InMemoryEventRepository(),
          ),
          photoRepositoryProvider.overrideWithValue(
            _DelayedPhotoRepository(photos.future),
          ),
        ],
        child: const MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: HomeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));

    await tester.tap(find.byIcon(Icons.auto_awesome));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('生成年度报告'), findsNothing);

    photos.complete([
      PetPhoto(
        id: 'photo-2024',
        petId: 'pet-mango',
        name: '只存在于相册的年份',
        url: 'memory://photo-2024.jpg',
        type: 'image',
        takenAt: '2024-08-01T12:00:00Z',
        createdAt: DateTime(2024, 8, 1),
      ),
      PetPhoto(
        id: 'video-2024',
        petId: 'pet-mango',
        name: '同年视频不计入照片',
        url: 'memory://video-2024.mp4',
        type: 'video',
        takenAt: '2024-08-02T12:00:00Z',
        createdAt: DateTime(2024, 8, 2),
      ),
      PetPhoto(
        id: 'audio-2024',
        petId: 'pet-mango',
        name: '同年音频不计入照片',
        url: 'memory://audio-2024.mp3',
        type: 'audio',
        takenAt: '2024-08-03T12:00:00Z',
        createdAt: DateTime(2024, 8, 3),
      ),
      PetPhoto(
        id: 'video-2023',
        petId: 'pet-mango',
        name: '纯视频年份',
        url: 'memory://video-2023.mp4',
        type: 'video',
        takenAt: '2023-08-01T12:00:00Z',
        createdAt: DateTime(2023, 8, 1),
      ),
      PetPhoto(
        id: 'lesson-audio-2022',
        petId: 'pet-mango',
        name: '网课音频年份',
        url: 'memory://lesson-audio-2022.mp3',
        type: 'audio',
        source: 'online_lesson',
        takenAt: '2022-08-01T12:00:00Z',
        createdAt: DateTime(2022, 8, 1),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('生成年度报告'), findsOneWidget);
    expect(find.text('2024 年度小传'), findsOneWidget);
    expect(find.text('2023 年度小传'), findsNothing);
    expect(find.text('2022 年度小传'), findsNothing);

    await tester.tap(
      find.ancestor(
        of: find.text('2024 年度小传'),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    for (var i = 0; i < 6; i++) {
      await tester.fling(find.byType(PageView), const Offset(0, -620), 1200);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
    }
    expect(find.text('图片回忆 1'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(0, -620), 1200);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.ios_share));
    await tester.pump(const Duration(milliseconds: 4200));

    expect(find.text('照片回忆'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });
}

class _DelayedPhotoRepository implements PhotoRepository {
  _DelayedPhotoRepository(this.photos);

  final Future<List<PetPhoto>> photos;

  @override
  Future<List<PetPhoto>> listPhotos(String petId) => photos;

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async => photo;

  @override
  Future<void> deletePhoto(String petId, String id) async {}

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) async => photo;

  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  }) async =>
      const {};
}
