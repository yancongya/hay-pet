import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum AIProviderType { openai, claude, deepseek, qwen, custom }

enum AICapability { text, vision }

class AIProviderPreset {
  const AIProviderPreset({
    required this.name,
    required this.baseUrl,
    required this.textModel,
    required this.visionModel,
  });

  final String name;
  final String baseUrl;
  final String textModel;
  final String visionModel;
}

class AIProviderConfig {
  const AIProviderConfig({
    required this.id,
    required this.name,
    required this.type,
    required this.baseUrl,
    required this.apiKey,
    required this.textModel,
    required this.visionModel,
    this.isBuiltIn = false,
  });

  final String id;
  final String name;
  final AIProviderType type;
  final String baseUrl;
  final String apiKey;
  final String textModel;
  final String visionModel;
  final bool isBuiltIn;

  bool get hasApiKey => apiKey.trim().isNotEmpty;

  String get maskedApiKey {
    final key = apiKey.trim();
    if (key.isEmpty) return '未配置密钥';
    if (key.length <= 4) return '••••';
    return '•••• ${key.substring(key.length - 4)}';
  }

  AIProviderConfig copyWith({
    String? id,
    String? name,
    AIProviderType? type,
    String? baseUrl,
    String? apiKey,
    String? textModel,
    String? visionModel,
    bool? isBuiltIn,
  }) {
    return AIProviderConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      textModel: textModel ?? this.textModel,
      visionModel: visionModel ?? this.visionModel,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type.name,
      'baseUrl': baseUrl,
      'apiKey': apiKey,
      'textModel': textModel,
      'visionModel': visionModel,
      'isBuiltIn': isBuiltIn,
    };
  }

  factory AIProviderConfig.fromJson(Map<String, dynamic> json) {
    return AIProviderConfig(
      id: json['id'] as String? ?? _generateId(),
      name: json['name'] as String? ?? 'OpenAI',
      type: _providerTypeFromName(json['type'] as String?),
      baseUrl: json['baseUrl'] as String? ?? '',
      apiKey: json['apiKey'] as String? ?? '',
      textModel: json['textModel'] as String? ?? '',
      visionModel: json['visionModel'] as String? ?? '',
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
    );
  }
}

class AICapabilityBinding {
  const AICapabilityBinding({
    this.textProviderId = '',
    this.textModel = '',
    this.visionProviderId = '',
    this.visionModel = '',
  });

  final String textProviderId;
  final String textModel;
  final String visionProviderId;
  final String visionModel;

  AICapabilityBinding copyWith({
    String? textProviderId,
    String? textModel,
    String? visionProviderId,
    String? visionModel,
  }) {
    return AICapabilityBinding(
      textProviderId: textProviderId ?? this.textProviderId,
      textModel: textModel ?? this.textModel,
      visionProviderId: visionProviderId ?? this.visionProviderId,
      visionModel: visionModel ?? this.visionModel,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'textProviderId': textProviderId,
      'textModel': textModel,
      'visionProviderId': visionProviderId,
      'visionModel': visionModel,
    };
  }

  factory AICapabilityBinding.fromJson(Map<String, dynamic> json) {
    return AICapabilityBinding(
      textProviderId: json['textProviderId'] as String? ?? '',
      textModel: json['textModel'] as String? ?? '',
      visionProviderId: json['visionProviderId'] as String? ?? '',
      visionModel: json['visionModel'] as String? ?? '',
    );
  }
}

class AITestResult {
  const AITestResult({required this.success, required this.message});

  final bool success;
  final String message;
}

class AITestState {
  const AITestState({this.running = false, this.result});

  final bool running;
  final AITestResult? result;
}

class AISettingsState {
  const AISettingsState({
    this.enabled = false,
    this.providers = const [],
    this.bindings = const AICapabilityBinding(),
    this.testing = const {},
    this.loading = true,
  });

  final bool enabled;
  final List<AIProviderConfig> providers;
  final AICapabilityBinding bindings;
  final Map<String, AITestState> testing;
  final bool loading;

  AISettingsState copyWith({
    bool? enabled,
    List<AIProviderConfig>? providers,
    AICapabilityBinding? bindings,
    Map<String, AITestState>? testing,
    bool? loading,
  }) {
    return AISettingsState(
      enabled: enabled ?? this.enabled,
      providers: providers ?? this.providers,
      bindings: bindings ?? this.bindings,
      testing: testing ?? this.testing,
      loading: loading ?? this.loading,
    );
  }
}

const providerPresets = <AIProviderType, AIProviderPreset>{
  AIProviderType.openai: AIProviderPreset(
    name: 'OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    textModel: 'gpt-4o-mini',
    visionModel: 'gpt-4o',
  ),
  AIProviderType.claude: AIProviderPreset(
    name: 'Claude',
    baseUrl: 'https://api.anthropic.com/v1',
    textModel: 'claude-sonnet-4-20250514',
    visionModel: 'claude-sonnet-4-20250514',
  ),
  AIProviderType.deepseek: AIProviderPreset(
    name: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    textModel: 'deepseek-chat',
    visionModel: 'deepseek-chat',
  ),
  AIProviderType.qwen: AIProviderPreset(
    name: '通义千问',
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    textModel: 'qwen-turbo',
    visionModel: 'qwen-vl-plus',
  ),
  AIProviderType.custom: AIProviderPreset(
    name: '自定义',
    baseUrl: '',
    textModel: '',
    visionModel: '',
  ),
};

final aiSettingsProvider =
    StateNotifierProvider<AISettingsNotifier, AISettingsState>((ref) {
  return AISettingsNotifier(http.Client());
});

class AISettingsNotifier extends StateNotifier<AISettingsState> {
  AISettingsNotifier(this._client) : super(const AISettingsState()) {
    load();
  }

  final http.Client _client;

  static const _enabledKey = 'ai.enabled';
  static const _providersKey = 'aiProviders';
  static const _bindingsKey = 'aiBindings';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    state = AISettingsState(
      enabled: prefs.getBool(_enabledKey) ?? false,
      providers: _loadProviders(prefs),
      bindings: _loadBindings(prefs),
      loading: false,
    );
  }

  Future<void> setEnabled(bool value) async {
    state = state.copyWith(enabled: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  Future<AIProviderConfig> addProvider(AIProviderType type) async {
    final preset = providerPresets[type]!;
    final provider = AIProviderConfig(
      id: _generateId(),
      name: preset.name,
      type: type,
      baseUrl: preset.baseUrl,
      apiKey: '',
      textModel: preset.textModel,
      visionModel: preset.visionModel,
    );
    state = state.copyWith(providers: [...state.providers, provider]);
    await _saveProviders();
    return provider;
  }

  Future<void> updateProvider(String id, AIProviderConfig provider) async {
    final providers = [
      for (final item in state.providers) item.id == id ? provider : item,
    ];
    final bindings = _syncBindingModels(state.bindings, provider);
    state = state.copyWith(providers: providers, bindings: bindings);
    await _saveProviders();
    await _saveBindings();
  }

  Future<void> removeProvider(String id) async {
    final bindings = state.bindings.copyWith(
      textProviderId: state.bindings.textProviderId == id ? '' : null,
      textModel: state.bindings.textProviderId == id ? '' : null,
      visionProviderId: state.bindings.visionProviderId == id ? '' : null,
      visionModel: state.bindings.visionProviderId == id ? '' : null,
    );
    state = state.copyWith(
      providers:
          state.providers.where((provider) => provider.id != id).toList(),
      bindings: bindings,
    );
    await _saveProviders();
    await _saveBindings();
  }

  Future<void> setTextBinding(String providerId, String model) async {
    state = state.copyWith(
      bindings: state.bindings.copyWith(
        textProviderId: providerId,
        textModel: model,
      ),
    );
    await _saveBindings();
  }

  Future<void> setVisionBinding(String providerId, String model) async {
    state = state.copyWith(
      bindings: state.bindings.copyWith(
        visionProviderId: providerId,
        visionModel: model,
      ),
    );
    await _saveBindings();
  }

  AITestState getTestState(String id, AICapability capability) {
    return state.testing[_testKey(id, capability)] ?? const AITestState();
  }

  Future<bool> testProvider(String id, AICapability capability) async {
    final provider = state.providers.where((item) => item.id == id).firstOrNull;
    if (provider == null) return false;

    final validation = _validateForTest(provider, capability);
    final key = _testKey(id, capability);
    if (validation != null) {
      state = state.copyWith(
        testing: {
          ...state.testing,
          key: AITestState(
              result: AITestResult(success: false, message: validation)),
        },
      );
      return false;
    }

    state = state.copyWith(
      testing: {...state.testing, key: const AITestState(running: true)},
    );

    try {
      final uri = Uri.parse(_joinChatCompletionsUrl(provider.baseUrl));
      final model = capability == AICapability.vision
          ? provider.visionModel.trim()
          : provider.textModel.trim();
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
                {'role': 'user', 'content': 'Hi'},
              ],
              'max_tokens': 5,
            }),
          )
          .timeout(const Duration(seconds: 20));

      final result = response.statusCode >= 200 && response.statusCode < 300
          ? const AITestResult(success: true, message: '连接成功')
          : AITestResult(
              success: false,
              message: _extractErrorMessage(response),
            );
      state = state.copyWith(
        testing: {...state.testing, key: AITestState(result: result)},
      );
      return result.success;
    } on FormatException {
      const result = AITestResult(success: false, message: 'Base URL 格式无效');
      state = state.copyWith(
        testing: {...state.testing, key: const AITestState(result: result)},
      );
      return false;
    } on TimeoutException {
      const result = AITestResult(success: false, message: '连接超时');
      state = state.copyWith(
        testing: {...state.testing, key: const AITestState(result: result)},
      );
      return false;
    } catch (error) {
      final result = AITestResult(success: false, message: '网络错误：$error');
      state = state.copyWith(
        testing: {...state.testing, key: AITestState(result: result)},
      );
      return false;
    }
  }

  Future<void> _saveProviders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _providersKey,
      jsonEncode(state.providers.map((provider) => provider.toJson()).toList()),
    );
  }

  Future<void> _saveBindings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bindingsKey, jsonEncode(state.bindings.toJson()));
  }

  static List<AIProviderConfig> _loadProviders(SharedPreferences prefs) {
    final stored = prefs.getString(_providersKey);
    if (stored != null && stored.isNotEmpty) {
      try {
        final decoded = jsonDecode(stored) as List<dynamic>;
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(AIProviderConfig.fromJson)
            .toList();
      } catch (_) {
        // 使用默认配置恢复，避免坏数据阻塞设置页。
      }
    }
    final preset = providerPresets[AIProviderType.openai]!;
    return [
      AIProviderConfig(
        id: _generateId(),
        name: preset.name,
        type: AIProviderType.openai,
        baseUrl: preset.baseUrl,
        apiKey: '',
        textModel: preset.textModel,
        visionModel: preset.visionModel,
      ),
    ];
  }

  static AICapabilityBinding _loadBindings(SharedPreferences prefs) {
    final stored = prefs.getString(_bindingsKey);
    if (stored != null && stored.isNotEmpty) {
      try {
        return AICapabilityBinding.fromJson(
          jsonDecode(stored) as Map<String, dynamic>,
        );
      } catch (_) {
        return const AICapabilityBinding();
      }
    }
    return const AICapabilityBinding();
  }
}

AICapabilityBinding _syncBindingModels(
  AICapabilityBinding bindings,
  AIProviderConfig provider,
) {
  return bindings.copyWith(
    textModel:
        bindings.textProviderId == provider.id ? provider.textModel : null,
    visionModel:
        bindings.visionProviderId == provider.id ? provider.visionModel : null,
  );
}

String? _validateForTest(AIProviderConfig provider, AICapability capability) {
  if (provider.apiKey.trim().isEmpty) return '请先填写 API Key';
  if (provider.apiKey.trim().toLowerCase() == 'demo') {
    return 'demo 密钥不能用于真实连接测试';
  }
  if (provider.baseUrl.trim().isEmpty) return '请先填写 Base URL';
  final model = capability == AICapability.vision
      ? provider.visionModel.trim()
      : provider.textModel.trim();
  if (model.isEmpty) return '请先填写模型名称';
  return null;
}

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

String _testKey(String id, AICapability capability) {
  return '$id-${capability.name}';
}

String _generateId() {
  return 'ai-${DateTime.now().millisecondsSinceEpoch}';
}

AIProviderType _providerTypeFromName(String? value) {
  return AIProviderType.values.firstWhere(
    (type) => type.name == value,
    orElse: () => AIProviderType.custom,
  );
}

extension FirstOrNullExtension<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    if (!iterator.moveNext()) return null;
    return iterator.current;
  }
}
