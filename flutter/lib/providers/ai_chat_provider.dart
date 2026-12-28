import '../utils/acquisition_expense.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import '../models/ai_chat.dart';
import '../services/account_storage_scope.dart';
import 'account_storage_providers.dart';
import 'server_endpoints_provider.dart';
import '../utils/taxonomy_resolver.dart';
import 'ai_settings_provider.dart';
import 'event_providers.dart';
import 'expense_providers.dart';
import 'pet_config_provider.dart';
import 'pet_providers.dart';
import 'photo_providers.dart';
import 'session_providers.dart';
import 'weight_providers.dart';

class AIChatState {
  const AIChatState({
    this.messages = const [],
    this.loading = true,
    this.sending = false,
    this.error,
    this.usingLocalFallback = true,
  });

  final List<AIChatMessage> messages;
  final bool loading;
  final bool sending;
  final String? error;
  final bool usingLocalFallback;

  AIChatState copyWith({
    List<AIChatMessage>? messages,
    bool? loading,
    bool? sending,
    String? error,
    bool? usingLocalFallback,
  }) {
    return AIChatState(
      messages: messages ?? this.messages,
      loading: loading ?? this.loading,
      sending: sending ?? this.sending,
      error: error,
      usingLocalFallback: usingLocalFallback ?? this.usingLocalFallback,
    );
  }
}

final aiChatHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final aiChatApiClientProvider =
    Provider<ApiClient>((ref) => ref.watch(accountApiClientProvider));

final aiChatProvider =
    StateNotifierProvider<AIChatNotifier, AIChatState>((ref) {
  return AIChatNotifier(
    ref,
    ref.watch(aiChatHttpClientProvider),
    ref.watch(aiChatApiClientProvider),
    ref.watch(accountStorageScopeProvider),
    ref.watch(serverEndpointsProvider.select((value) => value.saved.isEmpty)),
  )..load();
});

const aiQuickCommands = <AIQuickCommand>[
  AIQuickCommand(
    label: '健康总结',
    iconName: 'health',
    prompt: '请根据当前宠物的体重、事件和待办记录，给出一份简短健康总结。',
  ),
  AIQuickCommand(
    label: '体重趋势',
    iconName: 'weight',
    prompt: '分析最近体重趋势，指出是否稳定，并给出下一步记录建议。',
  ),
  AIQuickCommand(
    label: '花费分析',
    iconName: 'expense',
    prompt: '总结近期花费结构，找出主要支出类别和可优化的记录方式。',
  ),
  AIQuickCommand(
    label: '待办提醒',
    iconName: 'task',
    prompt: '检查当前待办和打卡任务，告诉我接下来优先处理什么。',
  ),
  AIQuickCommand(
    label: '相册总结',
    iconName: 'photo',
    prompt: '根据相册和记录附件情况，帮我总结最近有哪些照片或视频素材。',
  ),
];

class AIChatNotifier extends StateNotifier<AIChatState> {
  AIChatNotifier(this._ref, this._client, this._apiClient, this._scope,
      this._noConfiguredServers)
      : super(const AIChatState());

  final Ref _ref;
  final http.Client _client;
  final ApiClient _apiClient;

  final AccountStorageScope _scope;
  final bool _noConfiguredServers;
  static const _legacyStorageKey = 'ai.chat.messages.v1';
  String get _storageKey => _scope.preferenceKey(_legacyStorageKey);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final stored = _scope.isUsable
        ? prefs.getString(_storageKey) ??
            (_scope.kind == 'visitor' && _noConfiguredServers
                ? prefs.getString(_legacyStorageKey)
                : null)
        : null;
    final messages = <AIChatMessage>[];
    if (stored != null && stored.isNotEmpty) {
      try {
        final decoded = jsonDecode(stored) as List<dynamic>;
        messages.addAll(decoded
            .whereType<Map<String, dynamic>>()
            .map(AIChatMessage.fromJson)
            .where((message) => message.content.trim().isNotEmpty));
      } catch (_) {
        messages.clear();
      }
    }

    state = state.copyWith(
      messages: messages.isEmpty ? [_welcomeMessage()] : messages,
      loading: false,
      usingLocalFallback: !_hasReadyProvider(),
    );
    await _persist();
  }

  Future<void> send(String rawText) async {
    final text = rawText.trim();
    if (!mounted || !_scope.isUsable || text.isEmpty || state.sending) return;

    final userMessage = AIChatMessage(
      id: aiChatMessageId(),
      role: AIChatRole.user,
      content: text,
      createdAt: DateTime.now(),
    );
    final assistantId = aiChatMessageId();
    final pendingAssistant = AIChatMessage(
      id: assistantId,
      role: AIChatRole.assistant,
      content: '',
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      messages: [...state.messages, userMessage, pendingAssistant],
      sending: true,
      error: null,
    );
    await _persist();
    if (!mounted) return;

    final provider = _boundTextProvider();
    final context = _buildContext();
    _AIChatReply reply;
    var localFallback = false;

    try {
      reply = await _requestBackend(
        text,
        onDelta: (content) => _replaceAssistant(
          assistantId,
          content: content,
        ),
      );
    } catch (backendError) {
      if (!mounted) return;
      if (provider == null) {
        reply = _AIChatReply(
          content: _localReply(
            text,
            context,
            reason: '后端 AI 暂不可用，且当前未配置可用文本模型',
          ),
        );
        localFallback = true;
        state = state.copyWith(error: backendError.toString());
      } else {
        try {
          reply = _AIChatReply(
            content: await _requestProvider(provider, text, context),
          );
        } catch (providerError) {
          if (!mounted) return;
          reply = _AIChatReply(
            content: _localReply(text, context, reason: '模型请求失败，已使用本地摘要'),
          );
          localFallback = true;
          state = state.copyWith(error: providerError.toString());
        }
      }
    }

    if (!mounted) return;
    final assistant = AIChatMessage(
      id: assistantId,
      role: AIChatRole.assistant,
      content: reply.content,
      createdAt: DateTime.now(),
      toolCalls: reply.toolCalls,
      localFallback: localFallback,
    );
    state = state.copyWith(
      messages: [
        for (final message in state.messages)
          if (message.id == assistantId) assistant else message,
      ],
      sending: false,
      usingLocalFallback: localFallback || provider == null,
    );
    await _persist();
  }

  Future<void> clear() async {
    if (!mounted || !_scope.isUsable) return;
    state = state.copyWith(
      messages: [_welcomeMessage()],
      error: null,
      usingLocalFallback: !_hasReadyProvider(),
    );
    await _persist();
  }

  AIProviderConfig? _boundTextProvider() {
    final settings = _ref.read(aiSettingsProvider);
    if (!settings.enabled || settings.loading) return null;
    final providerId = settings.bindings.textProviderId;
    final provider = _findProvider(settings.providers, providerId);
    if (provider == null) return null;
    final model = _textModel(provider).trim();
    if (!provider.hasApiKey ||
        provider.baseUrl.trim().isEmpty ||
        model.isEmpty) {
      return null;
    }
    return provider;
  }

  bool _hasReadyProvider() => _boundTextProvider() != null;

  Future<_AIChatReply> _requestBackend(
    String userText, {
    required void Function(String content) onDelta,
  }) async {
    final session = _ref.read(sessionProvider);
    if (!session.isReal ||
        session.token == null ||
        !_ref.read(serverConfiguredProvider) ||
        session.backendUrl != normalizeAccountBackend(_apiClient.baseUrl)) {
      throw StateError('当前未连接自建服务端');
    }
    final pet = _ref.read(petStateProvider).activePet;
    final context = _buildContext();
    final messages = state.messages
        .where((message) =>
            message.role != AIChatRole.assistant || !message.localFallback)
        .where((message) => message.content.trim().isNotEmpty)
        .take(16)
        .map((message) => {
              'role': message.role == AIChatRole.user ? 'user' : 'assistant',
              'content': message.content,
            })
        .toList();
    messages.insert(0, {
      'role': 'system',
      'content':
          '以下是当前选中宠物的档案和记录基准。做健康总结、体重趋势、事件分析时必须优先基于这些信息，不要只按通用宠物模板回答。\n$context',
    });
    messages.add({'role': 'user', 'content': userText});

    final request = http.Request(
      'POST',
      Uri.parse('${_apiClient.baseUrl}/ai-chat/chat/stream'),
    )
      ..followRedirects = false
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'messages': messages, 'pet_id': pet?.id});
    if (session.token != null) {
      request.headers['Authorization'] = 'Bearer ${session.token}';
    }
    final response = await _client.send(request).timeout(
          const Duration(seconds: 20),
        );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('AI 后端流式请求失败 (${response.statusCode})');
    }
    var eventName = '';
    var streamedContent = '';
    Map<String, dynamic>? donePayload;
    List<AIToolCall> toolCalls = const [];
    await response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .forEach((line) {
      if (line.startsWith('event:')) {
        eventName = line.substring(6).trim();
        return;
      }
      if (!line.startsWith('data:')) return;
      final payload = jsonDecode(line.substring(5).trim());
      if (payload is! Map<String, dynamic>) return;
      if (eventName == 'delta') {
        streamedContent += payload['content']?.toString() ?? '';
        onDelta(streamedContent);
      } else if (eventName == 'meta') {
        toolCalls = _toolCallsFromPayload(payload);
      } else if (eventName == 'done') {
        donePayload = payload;
      }
    });
    final content = donePayload?['content']?.toString() ?? streamedContent;
    if (content.trim().isEmpty) {
      throw const FormatException('AI 后端流缺少 content');
    }
    final doneCalls = _toolCallsFromPayload(donePayload ?? const {});
    if (doneCalls.isNotEmpty) toolCalls = doneCalls;

    return _AIChatReply(
      content: session.isVisitor
          ? '${content.trim()}\n\n提示：当前未登录，后端会按演示数据回答。'
          : content.trim(),
      toolCalls: toolCalls,
    );
  }

  void _replaceAssistant(
    String id, {
    required String content,
    List<AIToolCall> toolCalls = const [],
  }) {
    if (!mounted) return;
    state = state.copyWith(
      messages: [
        for (final message in state.messages)
          if (message.id == id)
            AIChatMessage(
              id: message.id,
              role: message.role,
              content: content,
              createdAt: message.createdAt,
              toolCalls: toolCalls.isEmpty ? message.toolCalls : toolCalls,
              localFallback: message.localFallback,
            )
          else
            message,
      ],
    );
  }

  Future<String> _requestProvider(
    AIProviderConfig provider,
    String userText,
    String context,
  ) async {
    final uri = Uri.parse(_joinChatCompletionsUrl(provider.baseUrl));
    final model = _textModel(provider);
    final previous = state.messages
        .where((message) => message.content.trim().isNotEmpty)
        .take(16)
        .map((message) => {
              'role': message.role == AIChatRole.user ? 'user' : 'assistant',
              'content': message.content,
            })
        .toList();

    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer ${provider.apiKey.trim()}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'model': model,
            'messages': [
              {
                'role': 'system',
                'content':
                    '你是 HeyPet 的宠物护理和记录助手。基于用户给出的宠物数据回答，中文优先，结论要短、具体、可执行。不要编造没有出现在上下文中的医疗诊断。',
              },
              {'role': 'system', 'content': context},
              ...previous,
              {'role': 'user', 'content': userText},
            ],
            'temperature': 0.4,
          }),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(_extractErrorMessage(response));
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = decoded['choices'];
    if (choices is List && choices.isNotEmpty) {
      final first = choices.first;
      if (first is Map<String, dynamic>) {
        final message = first['message'];
        if (message is Map<String, dynamic>) {
          final content = message['content'];
          if (content is String && content.trim().isNotEmpty) {
            return content.trim();
          }
        }
        final text = first['text'];
        if (text is String && text.trim().isNotEmpty) return text.trim();
      }
    }
    throw const FormatException('AI 响应缺少 message.content');
  }

  String _buildContext() {
    final pet = _ref.read(petStateProvider).activePet;
    final weight = _ref.read(weightStateProvider);
    final expense = _ref.read(expenseStateProvider);
    final event = _ref.read(eventStateProvider);
    final photo = _ref.read(photoStateProvider);
    final taxonomy = TaxonomyResolver(_ref.read(petConfigProvider).config);

    final latestWeight = weight.records.firstOrNull;
    final recentWeights = weight.records.take(5).map((record) {
      return '${record.date}: ${record.weight.toStringAsFixed(1)}${record.unit}';
    }).join('；');
    final topExpenses = expense.byCategory.take(3).map((item) {
      return '${taxonomy.expenseLabel(item.category)} ¥${item.amount.toStringAsFixed(2)}';
    }).join('；');
    final pending = event.pendingTasks.take(5).map((task) {
      final due = task.nextDueDate == null ? '' : '，到期 ${task.nextDueDate}';
      return '${task.description}$due';
    }).join('；');
    final recentEvents = event.sortedRecords.take(5).map((record) {
      return '${record.date}: ${record.description}';
    }).join('；');
    final recordAttachments =
        photo.photos.where((item) => item.isRecordAttachment).length;

    return [
      '当前宠物：${pet?.name ?? '未选择'}',
      '类型/品种/颜色：${pet?.type ?? '-'} / ${pet?.species ?? '-'} / ${pet?.color ?? '-'}',
      '生日：${pet?.birthDate ?? '-'}；性别：${pet?.gender ?? '-'}',
      '签订契约时间：${pet?.contractDate ?? '-'}；脚环/编号：${pet?.bandNumber ?? '-'}',
      '出生地：${pet?.birthplace ?? '-'}；繁育人：${pet?.breeder ?? '-'}',
      '档案备注：${pet?.notes ?? '-'}',
      '最新体重：${latestWeight == null ? '暂无' : '${latestWeight.weight}${latestWeight.unit}（${latestWeight.date}）'}',
      '最近体重：${recentWeights.isEmpty ? '暂无' : recentWeights}',
      '花费：共 ${expense.records.length} 条，总计 ¥${(expense.totalAmount + (acquisitionExpense(pet) ?? 0)).toStringAsFixed(2)}；主要类别：${topExpenses.isEmpty ? '暂无' : topExpenses}',
      '事件：共 ${event.records.length} 条；待办：${pending.isEmpty ? '暂无' : pending}',
      '最近事件：${recentEvents.isEmpty ? '暂无' : recentEvents}',
      '相册：共 ${photo.photos.length} 个素材，视频 ${photo.photos.where((item) => item.isVideo).length} 个，收藏 ${photo.photos.where((item) => item.isFavorite).length} 个，记录附件 $recordAttachments 个。',
    ].join('\n');
  }

  String _localReply(
    String prompt,
    String context, {
    required String reason,
  }) {
    final lower = prompt.toLowerCase();
    final pet = _ref.read(petStateProvider).activePet;
    final weight = _ref.read(weightStateProvider);
    final expense = _ref.read(expenseStateProvider);
    final event = _ref.read(eventStateProvider);
    final photo = _ref.read(photoStateProvider);
    final taxonomy = TaxonomyResolver(_ref.read(petConfigProvider).config);
    final name = pet?.name ?? '当前宠物';

    if (lower.contains('体重') || prompt.contains('趋势')) {
      final latest = weight.records.firstOrNull;
      final previous = weight.records.length > 1 ? weight.records[1] : null;
      final change = previous == null ? 0.0 : latest!.grams - previous.grams;
      return [
        '$reason。',
        latest == null
            ? '$name 还没有体重记录，建议先补一条基准体重。'
            : '$name 最新体重是 ${latest.weight.toStringAsFixed(1)}${latest.unit}，记录日期 ${latest.date}。',
        '体重记录共 ${weight.records.length} 条，最近两次变化 ${change.toStringAsFixed(1)}g。',
      ].join('\n');
    }
    if (lower.contains('花费') || prompt.contains('支出')) {
      final top = expense.byCategory.take(3).map((item) {
        return '${taxonomy.expenseLabel(item.category)} ¥${item.amount.toStringAsFixed(2)}';
      }).join('、');
      return [
        '$reason。',
        '$name 当前花费记录 ${expense.records.length} 条，总计 ¥${(expense.totalAmount + (acquisitionExpense(pet) ?? 0)).toStringAsFixed(2)}。',
        top.isEmpty ? '还没有可分析的花费类别。' : '主要类别是 $top。',
      ].join('\n');
    }
    if (lower.contains('待办') ||
        prompt.contains('打卡') ||
        prompt.contains('提醒')) {
      final pending = event.pendingTasks;
      return [
        '$reason。',
        pending.isEmpty
            ? '$name 当前没有逾期或今天待处理的打卡任务。'
            : '$name 当前有 ${pending.length} 个待处理任务，优先处理 ${pending.first.description}。',
        '建议完成后补充备注或附件，方便后续追踪。',
      ].join('\n');
    }
    if (lower.contains('相册') || lower.contains('照片') || lower.contains('视频')) {
      return [
        '$reason。',
        '$name 相册共有 ${photo.photos.length} 个素材，其中视频 ${photo.photos.where((item) => item.isVideo).length} 个，记录附件 ${photo.photos.where((item) => item.isRecordAttachment).length} 个。',
        '可以优先给体重、花费、事件附件补标签，后续检索会更稳定。',
      ].join('\n');
    }

    return [
      '$reason。',
      '这是基于当前 HeyPet 数据生成的摘要：',
      context,
      '建议下一步：保持体重、花费、事件三类记录都有日期和备注；遇到异常状态时及时补充照片或视频附件。',
    ].join('\n');
  }

  Future<void> _persist() async {
    if (!mounted || !_scope.isUsable) return;
    final value =
        jsonEncode(state.messages.map((message) => message.toJson()).toList());
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    await prefs.setString(_storageKey, value);
  }
}

class _AIChatReply {
  const _AIChatReply({required this.content, this.toolCalls = const []});

  final String content;
  final List<AIToolCall> toolCalls;
}

List<AIToolCall> _toolCallsFromPayload(Map<String, dynamic> payload) {
  return (payload['tool_calls'] as List<dynamic>? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(AIToolCall.fromJson)
      .toList();
}

AIChatMessage _welcomeMessage() {
  return AIChatMessage(
    id: aiChatMessageId(),
    role: AIChatRole.assistant,
    content: '我是 HeyPet AI 助手。可以帮你总结健康、体重趋势、花费结构、打卡待办和相册附件。',
    createdAt: DateTime.now(),
    localFallback: true,
  );
}

String _textModel(AIProviderConfig provider) => provider.textModel.trim();

String _joinChatCompletionsUrl(String baseUrl) {
  final trimmed = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
  return '$trimmed/chat/completions';
}

String _extractErrorMessage(http.Response response) {
  try {
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final error = decoded['error'];
    if (error is Map<String, dynamic>) {
      final message = error['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    final message = decoded['message'];
    if (message is String && message.isNotEmpty) return message;
  } catch (_) {
    // Fall through to HTTP status.
  }
  return 'HTTP ${response.statusCode}';
}

AIProviderConfig? _findProvider(
  List<AIProviderConfig> providers,
  String providerId,
) {
  for (final provider in providers) {
    if (provider.id == providerId) return provider;
  }
  return null;
}
