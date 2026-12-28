import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/ai_chat.dart';
import 'package:haypet_mobile/providers/ai_chat_provider.dart';
import 'package:haypet_mobile/providers/ai_settings_provider.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/ai/ai_chat_screen.dart';
import 'package:haypet_mobile/screens/settings/ai_settings_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/specialized_ui_fixture.dart';

void main() {
  setUpAll(loadSpecializedQaFonts);
  for (final brightness in Brightness.values) {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
      testWidgets(
          'AI chat actual send and safe controls at $brightness $width $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const call = AIToolCall(
            name: 'pet_records_weight_history_query',
            duration: 38,
            arguments: {'kind': 'weight'},
            result: {'count': 3});
        SharedPreferences.setMockInitialValues({
          'ai.chat.messages.v1': jsonEncode([
            AIChatMessage(
                id: 'qa-tool',
                role: AIChatRole.assistant,
                content: '本地测试摘要',
                createdAt: DateTime(2026),
                toolCalls: const [call]).toJson()
          ])
        });
        final client =
            MockClient((_) async => http.Response('Unavailable', 503));
        addTearDown(client.close);
        final container = ProviderContainer(overrides: [
          aiChatHttpClientProvider.overrideWithValue(client),
          aiChatApiClientProvider.overrideWithValue(
              ApiClient(baseUrl: 'http://test.invalid/api/v1')),
          aiSettingsProvider.overrideWith((ref) => AISettingsNotifier(client)),
          petRepositoryProvider
              .overrideWithValue(InMemoryPetRepository(seedMock: true)),
          weightRepositoryProvider
              .overrideWithValue(InMemoryWeightRepository(seedMock: true)),
          expenseRepositoryProvider
              .overrideWithValue(InMemoryExpenseRepository(seedMock: true)),
          eventRepositoryProvider
              .overrideWithValue(InMemoryEventRepository(seedMock: true)),
          photoRepositoryProvider
              .overrideWithValue(InMemoryPhotoRepository(seedMock: true)),
        ]);
        addTearDown(container.dispose);
        await container.read(sessionProvider.notifier).load();
        await container.read(petStateProvider.notifier).loadPets();
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child:
                specialQaApp(const AIChatScreen(), brightness, scale: scale)));
        await tester.pumpAndSettle();
        if (width == 320) {
          final tool = find.text(call.name);
          await tester.ensureVisible(tool);
          final target =
              find.ancestor(of: tool, matching: find.byType(InkWell)).first;
          expect(tester.getSize(target).height, greaterThanOrEqualTo(48));
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(find.text('调用参数'), findsOneWidget);
          await captureSpecializedQa(
              tester, 'ai-tool-$brightness-$width-$scale');
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        final send = find.descendant(
            of: find.byTooltip('发送消息'), matching: find.byType(FilledButton));
        expect(tester.widget<FilledButton>(send).onPressed, isNull);
        await tester.enterText(find.byType(TextField), '体重趋势');
        await tester.pump();
        expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
        expect(tester.getSize(send).height, greaterThanOrEqualTo(48));
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(
            container.read(aiChatProvider).messages.last.content, isNotEmpty);
        expect(container.read(aiChatProvider).usingLocalFallback, isTrue);
        expect(tester.widget<FilledButton>(send).onPressed, isNull);
        await captureSpecializedQa(tester, 'ai-chat-$brightness-$width-$scale');
        expect(tester.takeException(), isNull);
      });
      testWidgets(
          'AI binding wheel confirms correct vision model at $brightness $width $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const providers = [
          AIProviderConfig(
              id: 'a',
              name: 'QA Alpha',
              type: AIProviderType.openai,
              baseUrl: 'https://a.invalid/v1',
              apiKey: '',
              textModel: 'alpha-text',
              visionModel: 'alpha-vision'),
          AIProviderConfig(
              id: 'b',
              name: 'QA Beta',
              type: AIProviderType.custom,
              baseUrl: 'https://b.invalid/v1',
              apiKey: '',
              textModel: 'beta-text',
              visionModel: 'beta-vision'),
        ];
        SharedPreferences.setMockInitialValues({
          'aiProviders': jsonEncode(providers.map((p) => p.toJson()).toList()),
        });
        final client =
            MockClient((_) async => throw StateError('no network allowed'));
        addTearDown(client.close);
        final container = ProviderContainer(overrides: [
          aiSettingsProvider.overrideWith((ref) => AISettingsNotifier(client)),
        ]);
        addTearDown(container.dispose);
        await container.read(aiSettingsProvider.notifier).load();
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: specialQaApp(const AISettingsScreen(), brightness,
                scale: scale)));
        await tester.pumpAndSettle();
        await captureSpecializedQa(
            tester, 'ai-settings-$brightness-$width-$scale');
        final vision = find.text('视觉能力');
        await tester.scrollUntilVisible(vision, 120,
            scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(vision);
        await tester.pumpAndSettle();
        expect(vision.hitTestable(), findsOneWidget);
        await tester.tap(vision);
        await tester.pumpAndSettle();
        final option =
            find.byKey(const ValueKey('haypet-select-wheel-option-1'));
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(container.read(aiSettingsProvider).bindings.visionProviderId,
            isNot('b'));
        await captureSpecializedQa(
            tester, 'ai-binding-$brightness-$width-$scale');
        await tester.tap(find.byKey(const ValueKey('haypet-select-confirm')));
        await tester.pumpAndSettle();
        expect(
            container.read(aiSettingsProvider).bindings.visionProviderId, 'b');
        expect(container.read(aiSettingsProvider).bindings.visionModel,
            'beta-vision');
        if (width == 320) {
          final entry = find.text('服务商管理');
          await tester.scrollUntilVisible(entry, -120,
              scrollable: find.byType(Scrollable).first);
          await tester.ensureVisible(entry);
          await tester.pumpAndSettle();
          expect(entry.hitTestable(), findsOneWidget);
          await tester.tap(entry);
          await tester.pumpAndSettle();
          final textTest = find.widgetWithText(OutlinedButton, '测试文本').first;
          await tester.scrollUntilVisible(textTest, 120,
              scrollable: find.byType(Scrollable).first);
          await tester.ensureVisible(textTest);
          await tester.pumpAndSettle();
          expect(textTest.hitTestable(), findsOneWidget);
          await captureSpecializedQa(
              tester, 'ai-provider-$brightness-$width-$scale');
          await tester.tap(textTest);
          await tester.pumpAndSettle();
          final result =
              container.read(aiSettingsProvider).testing['a-text']?.result;
          expect(result, isNotNull);
          expect(result!.success, isFalse);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
