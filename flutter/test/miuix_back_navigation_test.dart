import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/record_type.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/record_form_provider.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/theme/appearance.dart';
import 'package:haypet_mobile/widgets/hay_pet_bottom_bar.dart';
import 'package:haypet_mobile/widgets/record/image_upload_widget.dart';
import 'package:haypet_mobile/widgets/record/record_form_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _imageUrl =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC';

Future<void> _gesture(WidgetTester tester, String method,
    [Map<String, Object?>? data]) async {
  final message =
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, data));
  await tester.binding.defaultBinaryMessenger
      .handlePlatformMessage('flutter/backgesture', message, (ByteData? _) {});
  await tester.pump();
}

Future<void> _beginGesture(WidgetTester tester) async {
  await _gesture(tester, 'startBackGesture', {
    'touchOffset': <double>[5, 300],
    'progress': 0.0,
    'swipeEdge': 0,
  });
  await _gesture(tester, 'updateBackGestureProgress', {
    'touchOffset': <double>[100, 300],
    'progress': .35,
    'swipeEdge': 0,
  });
}

Future<ProviderContainer> _mount(
  WidgetTester tester, {
  required Widget home,
  VoidCallback? release,
  InMemoryPetRepository? pets,
  InMemoryPhotoRepository? photos,
  bool predictiveBack = true,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 882);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final db = AppDatabase.memory();
  final repo = pets ?? InMemoryPetRepository();
  if (pets == null) {
    await repo.createPet(const PetDraft(name: 'QA Pet'));
  }
  final media = MediaAccessService(
    client: ApiClient(baseUrl: 'https://example.test/api/v1'),
    isCurrentSession: () => true,
    localUseFactory: (kind, {sources = const []}) async =>
        MediaUse(release: () async => release?.call()),
  );
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    petRepositoryProvider.overrideWithValue(repo),
    mediaAccessProvider.overrideWithValue(media),
    if (photos != null) photoRepositoryProvider.overrideWithValue(photos),
    userTagRepositoryProvider.overrideWithValue(InMemoryUserTagRepository()),
    unifiedRecordsProvider.overrideWithValue(const []),
  ]);
  addTearDown(() async {
    container.dispose();
    media.dispose();
    await db.close();
  });
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: HayPetTheme.forBrightness(Brightness.light,
          appearance: HayPetAppearance(predictiveBack: predictiveBack)),
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
  return container;
}

Widget _editorHome({EventRecord? event}) => Consumer(
    builder: (context, ref, child) => Scaffold(
            body: TextButton(
          onPressed: () {
            final notifier = ref.read(recordFormProvider.notifier);
            if (event == null) {
              notifier.openForm(RecordType.weight);
            } else {
              notifier.openEdit(event, RecordType.event);
            }
            RecordFormDialog.show(context);
          },
          child: const Text('Open editor'),
        )));

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Open editor'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'ordinary back closes composer once with predictive animation switched off',
      (tester) async {
    final container =
        await _mount(tester, home: _editorHome(), predictiveBack: false);
    await _open(tester);
    final editor = find.byType(RecordFormDialog);
    expect(
        Theme.of(tester.element(editor))
            .pageTransitionsTheme
            .builders[TargetPlatform.android],
        isA<ZoomPageTransitionsBuilder>());
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(container.read(recordFormProvider).isOpen, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('composer predictive cancel keeps draft; commit pops once',
      (tester) async {
    var releases = 0;
    final container =
        await _mount(tester, home: _editorHome(), release: () => releases++);
    await _open(tester);
    final editor = find.byType(RecordFormDialog);
    final route =
        ModalRoute.of(tester.element(editor))! as MaterialPageRoute<void>;
    expect(route.popGestureEnabled, isTrue);
    expect(container.read(recordFormProvider).isOpen, isTrue);
    final input = find.byType(TextField).first;
    await tester.enterText(input, 'Keep draft');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _beginGesture(tester);
    expect(route.popGestureInProgress, isTrue);
    expect(container.read(recordFormProvider).isOpen, isTrue);
    await _gesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(editor, findsOneWidget);
    expect(find.text('Keep draft'), findsOneWidget);
    expect(route.popGestureInProgress, isFalse);
    expect(container.read(recordFormProvider).isOpen, isTrue);
    expect(releases, 0);
    await _beginGesture(tester);
    expect(route.popGestureInProgress, isTrue);
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(find.text('Open editor'), findsOneWidget);
    expect(container.read(recordFormProvider).isOpen, isFalse);
    expect(releases, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'committed Back closes event detail before the editor and keeps draft',
      (tester) async {
    final event = EventRecord(
      id: 'fixture-event',
      petId: 'fixture-pet',
      recordType: 'online_lesson',
      description: 'Keep old',
      date: '2026-11-06T10:00:00',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    var releases = 0;
    final container = await _mount(tester,
        home: _editorHome(event: event), release: () => releases++);
    await _open(tester);
    final editor = find.byType(RecordFormDialog);
    final description = find.byWidgetPredicate((widget) =>
        widget is TextField && widget.controller?.text == event.description);
    await tester.enterText(description, 'Draft persists');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    // Record uploader is part of this detail. Busy must veto navigation.
    final upload =
        tester.widget<ImageUploadWidget>(find.byType(ImageUploadWidget));
    upload.onBusyChanged!(true);
    await tester.pump();
    await tester.binding.handlePopRoute();
    // The busy progress indicator deliberately never settles.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Draft persists'), findsOneWidget);
    expect(container.read(recordFormProvider).isEditing, isTrue);
    upload.onBusyChanged!(false);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(editor, findsOneWidget);
    expect(find.text('继续编辑事件'), findsOneWidget);
    expect(container.read(recordFormProvider).isOpen, isTrue);
    expect(releases, 0);
    await tester.tap(find.text('继续编辑事件'));
    await tester.pumpAndSettle();
    expect(find.text('Draft persists'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(find.text('Open editor'), findsOneWidget);
    expect(container.read(recordFormProvider).isEditing, isFalse);
    expect(releases, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'explicit editor cancel clears the same state; busy blocks system Back',
      (tester) async {
    final container = await _mount(tester, home: _editorHome());
    await _open(tester);
    final upload =
        tester.widget<ImageUploadWidget>(find.byType(ImageUploadWidget));
    upload.onBusyChanged!(true);
    await tester.pump();
    await tester.binding.handlePopRoute();
    // The busy progress indicator deliberately never settles.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RecordFormDialog), findsOneWidget);
    expect(container.read(recordFormProvider).isOpen, isTrue);
    upload.onBusyChanged!(false);
    await tester.pump();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormDialog), findsNothing);
    expect(container.read(recordFormProvider).isOpen, isFalse);
    expect(find.text('Open editor'), findsOneWidget);
  });

  testWidgets('root primary tabs return Home before platform exit',
      (tester) async {
    await _mount(tester, home: const HomeScreen());
    for (final index in [1, 2, 4]) {
      await tester.tap(find.byKey(ValueKey('bottom-tab-$index')));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<HayPetBottomBar>(find.byType(HayPetBottomBar))
              .currentIndex,
          index);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<HayPetBottomBar>(find.byType(HayPetBottomBar))
              .currentIndex,
          0);
    }
    final route = ModalRoute.of(tester.element(find.byType(HomeScreen)))!;
    expect(route.popDisposition, RoutePopDisposition.bubble);
    expect(tester.takeException(), isNull);
  });

  testWidgets('album viewer is a page; modal delete cancel stays in viewer',
      (tester) async {
    final pets = InMemoryPetRepository();
    final pet = await pets.createPet(const PetDraft(name: 'QA Pet'));
    final photos = InMemoryPhotoRepository();
    final now = DateTime.now();
    await photos.createPhoto(
        pet.id,
        PetPhoto(
            id: 'fixture-photo',
            petId: pet.id,
            name: 'Fixture photo',
            url: _imageUrl,
            createdAt: now));
    await _mount(tester,
        home: const Scaffold(body: PhotosScreen()), pets: pets, photos: photos);
    await tester.tap(find.text('Fixture photo'));
    await tester.pumpAndSettle();
    final close = find.byTooltip('关闭预览');
    expect(close, findsOneWidget);
    final route = ModalRoute.of(tester.element(close))!;
    expect(route, isA<MaterialPageRoute<void>>());
    await tester.tap(find.byTooltip('删除照片'));
    await tester.pumpAndSettle();
    expect(find.text('删除照片？'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(close, findsOneWidget);
    expect((await photos.listPhotos(pet.id)).single.id, 'fixture-photo');
    await _beginGesture(tester);
    expect(route.popGestureInProgress, isTrue);
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(close, findsNothing);
    expect(find.text('Fixture photo'), findsOneWidget);
    expect((await photos.listPhotos(pet.id)).single.id, 'fixture-photo');
    expect(tester.takeException(), isNull);
  });
}
