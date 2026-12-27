enum AIChatRole { user, assistant }

class AIChatMessage {
  const AIChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.toolCalls = const [],
    this.localFallback = false,
  });

  final String id;
  final AIChatRole role;
  final String content;
  final DateTime createdAt;
  final List<AIToolCall> toolCalls;
  final bool localFallback;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'role': role.name,
      'content': content,
      'createdAt': createdAt.toIso8601String(),
      'toolCalls': toolCalls.map((call) => call.toJson()).toList(),
      'localFallback': localFallback,
    };
  }

  factory AIChatMessage.fromJson(Map<String, dynamic> json) {
    return AIChatMessage(
      id: json['id'] as String? ?? _messageId(),
      role: AIChatRole.values.firstWhere(
        (role) => role.name == json['role'],
        orElse: () => AIChatRole.assistant,
      ),
      content: json['content'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      toolCalls: (json['toolCalls'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AIToolCall.fromJson)
          .toList(),
      localFallback: json['localFallback'] as bool? ?? false,
    );
  }
}

class AIToolCall {
  const AIToolCall({
    required this.name,
    this.arguments = const {},
    this.result,
    this.status = 'success',
    this.duration = 0,
  });

  final String name;
  final Map<String, dynamic> arguments;
  final Object? result;
  final String status;
  final int duration;

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'arguments': arguments,
      'result': result,
      'status': status,
      'duration': duration,
    };
  }

  factory AIToolCall.fromJson(Map<String, dynamic> json) {
    return AIToolCall(
      name: json['name'] as String? ?? 'tool',
      arguments: json['arguments'] is Map<String, dynamic>
          ? json['arguments'] as Map<String, dynamic>
          : const {},
      result: json['result'],
      status: json['status'] as String? ?? 'success',
      duration: (json['duration'] as num?)?.toInt() ?? 0,
    );
  }
}

class AIQuickCommand {
  const AIQuickCommand({
    required this.label,
    required this.prompt,
    required this.iconName,
  });

  final String label;
  final String prompt;
  final String iconName;
}

String aiChatMessageId({DateTime? now}) => _messageId(now: now);

// Browser clocks can return the same timestamp for consecutive messages.
int _nextMessageId = 0;

String _messageId({DateTime? now}) =>
    'chat-${(now ?? DateTime.now()).microsecondsSinceEpoch}-${_nextMessageId++}';
