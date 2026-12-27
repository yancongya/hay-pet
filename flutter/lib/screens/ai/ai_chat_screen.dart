import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/ai_chat.dart';
import '../../providers/ai_chat_provider.dart';
import '../../providers/ai_settings_provider.dart';
import '../../services/media_access_service.dart';
import '../../theme/tokens.dart';
import '../../utils/user_facing_error.dart';
import '../../widgets/common/media_image.dart';
import '../settings/ai_settings_screen.dart';

class AIChatScreen extends ConsumerStatefulWidget {
  const AIChatScreen({super.key});

  @override
  ConsumerState<AIChatScreen> createState() => _AIChatScreenState();
}

class _AIChatScreenState extends ConsumerState<AIChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiChatProvider);
    final aiSettings = ref.watch(aiSettingsProvider);

    ref.listen(aiChatProvider.select((value) => value.messages.length),
        (_, __) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    });

    return Scaffold(
      backgroundColor: HayPetSurface.scaffold(context),
      appBar: AppBar(
        backgroundColor: HayPetSurface.header(context),
        foregroundColor: HayPetText.primary(context),
        surfaceTintColor: Colors.transparent,
        title: const Text('AI 助手'),
        actions: [
          IconButton(
            tooltip: '清空对话',
            onPressed: state.sending
                ? null
                : () => ref.read(aiChatProvider.notifier).clear(),
            icon: const Icon(Icons.delete_outline),
          ),
          IconButton(
            tooltip: 'AI 设置',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AISettingsScreen()),
              );
            },
            icon: const Icon(Icons.tune_outlined),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (!aiSettings.enabled || state.usingLocalFallback)
              _StatusBanner(
                text: aiSettings.enabled
                    ? '模型未连通，当前显示本地摘要回答'
                    : 'AI 未启用，当前使用本地演示回答',
                onSettingsTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AISettingsScreen()),
                  );
                },
              ),
            _QuickCommands(
              enabled: !state.sending,
              onTap: (command) => _send(command.prompt),
            ),
            Expanded(
              child: state.loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        HayPetSpacing.lg,
                        HayPetSpacing.md,
                        HayPetSpacing.lg,
                        HayPetSpacing.xl,
                      ),
                      itemCount:
                          state.messages.length + (state.sending ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= state.messages.length) {
                          return const _TypingBubble();
                        }
                        return _MessageBubble(message: state.messages[index]);
                      },
                    ),
            ),
            _Composer(
              controller: _controller,
              sending: state.sending,
              onSend: () => _send(_controller.text),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    _controller.clear();
    await ref.read(aiChatProvider.notifier).send(text);
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: HayPetDuration.normal,
      curve: Curves.easeOut,
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.text, required this.onSettingsTap});

  final String text;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        HayPetSpacing.lg,
        HayPetSpacing.md,
        HayPetSpacing.lg,
        0,
      ),
      padding: const EdgeInsets.all(HayPetSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: HayPetRadius.mdAll,
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
            size: HayPetIconSize.sm,
          ),
          const SizedBox(width: HayPetSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: onSettingsTap,
            child: const Text('设置'),
          ),
        ],
      ),
    );
  }
}

Future<void> _showToolCallDetails(BuildContext context, AIToolCall call) {
  const encoder = JsonEncoder.withIndent('  ');
  String pretty(Object? value) {
    try {
      return encoder.convert(value is String ? jsonDecode(value) : value);
    } catch (_) {
      return value?.toString() ?? '-';
    }
  }

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(call.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                '${call.status} · ${call.duration}ms',
                style: TextStyle(color: HayPetText.secondary(context)),
              ),
              const SizedBox(height: 18),
              const Text('调用参数', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              SelectableText(pretty(call.arguments)),
              const SizedBox(height: 18),
              const Text('执行结果', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              SelectableText(pretty(call.result)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _QuickCommands extends StatelessWidget {
  const _QuickCommands({required this.enabled, required this.onTap});

  final bool enabled;
  final ValueChanged<AIQuickCommand> onTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        HayPetSpacing.lg,
        HayPetSpacing.md,
        HayPetSpacing.lg,
        HayPetSpacing.sm,
      ),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final command in aiQuickCommands) ...[
            OutlinedButton.icon(
              onPressed: enabled ? () => onTap(command) : null,
              icon: Icon(
                _commandIcon(command.iconName),
                size: HayPetIconSize.xs,
                color: enabled ? Theme.of(context).colorScheme.primary : null,
              ),
              label: Text(command.label),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: HayPetSurface.card(context),
                foregroundColor: HayPetText.primary(context),
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
                side: BorderSide(color: HayPetBorder.card(context)),
                shape: const StadiumBorder(),
              ),
            ),
            const SizedBox(width: HayPetSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final AIChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == AIChatRole.user;
    final color = isUser
        ? Theme.of(context).colorScheme.primaryContainer
        : HayPetSurface.card(context);
    final textColor = isUser
        ? Theme.of(context).colorScheme.onPrimaryContainer
        : HayPetText.primary(context);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: MediaQuery.sizeOf(context).width * 0.82,
        margin: const EdgeInsets.only(bottom: HayPetSpacing.md),
        padding: const EdgeInsets.all(HayPetSpacing.md),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(HayPetRadius.lg),
            topRight: const Radius.circular(HayPetRadius.lg),
            bottomLeft:
                Radius.circular(isUser ? HayPetRadius.lg : HayPetRadius.sm),
            bottomRight:
                Radius.circular(isUser ? HayPetRadius.sm : HayPetRadius.lg),
          ),
          border: Border.all(color: HayPetBorder.card(context)),
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            isUser
                ? Text(
                    message.content,
                    style: TextStyle(
                      color: textColor,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : _MarkdownMessage(
                    data: message.content,
                    color: textColor,
                  ),
            const SizedBox(height: HayPetSpacing.sm),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.localFallback && !isUser) ...[
                  Icon(
                    Icons.offline_bolt_outlined,
                    color: HayPetText.tertiary(context),
                    size: HayPetIconSize.xs,
                  ),
                  const SizedBox(width: HayPetSpacing.xs),
                ],
                Text(
                  DateFormat('HH:mm').format(message.createdAt),
                  style: TextStyle(
                    color: isUser
                        ? Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer
                            .withValues(alpha: 0.72)
                        : HayPetText.tertiary(context),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            if (message.toolCalls.isNotEmpty) ...[
              const SizedBox(height: HayPetSpacing.sm),
              Wrap(
                spacing: HayPetSpacing.xs,
                runSpacing: HayPetSpacing.xs,
                children: [
                  for (final call in message.toolCalls)
                    _ToolCallChip(call: call),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MarkdownMessage extends StatelessWidget {
  const _MarkdownMessage({required this.data, required this.color});

  final String data;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final secondary = HayPetText.secondary(context);
    final codeBg = HayPetSurface.input(context);
    final base = TextStyle(
      color: color,
      height: 1.45,
      fontWeight: FontWeight.w600,
      fontSize: 14,
    );

    return LayoutBuilder(builder: (context, constraints) {
      final imageWidth = constraints.maxWidth.isFinite
          ? constraints.maxWidth.clamp(0.0, 320.0)
          : 320.0;
      Widget imageError(
              BuildContext context, Object error, StackTrace? stack) =>
          Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.broken_image_outlined),
            const SizedBox(height: HayPetSpacing.xs),
            Text(
                error is MediaAccessException
                    ? userFacingError(error)
                    : '图片无法加载',
                textAlign: TextAlign.center,
                style: base),
          ]));
      return MarkdownBody(
        data: data,
        selectable: false,
        softLineBreak: true,
        imageBuilder: (uri, title, alt) {
          // Chat content must not open arbitrary local files on native clients.
          final allowed = const {'http', 'https'}.contains(uri.scheme) ||
              (uri.scheme == 'data' &&
                  uri.toString().startsWith('data:image/')) ||
              (!uri.hasScheme &&
                  !uri.hasAuthority &&
                  (uri.path.startsWith('/uploads/') ||
                      uri.path.startsWith('/defaults/')));
          return Semantics(
            image: true,
            label: alt?.trim().isNotEmpty == true ? alt : '聊天图片',
            child: SizedBox(
              width: imageWidth,
              height: 200,
              child: allowed
                  ? MediaImage(uri.toString(),
                      fit: BoxFit.contain, errorBuilder: imageError)
                  : imageError(
                      context, const FormatException('Invalid image'), null),
            ),
          );
        },
        styleSheet: MarkdownStyleSheet(
          p: base,
          strong: base.copyWith(fontWeight: FontWeight.w900),
          em: base.copyWith(fontStyle: FontStyle.italic),
          h1: base.copyWith(fontSize: 20, fontWeight: FontWeight.w900),
          h2: base.copyWith(fontSize: 18, fontWeight: FontWeight.w900),
          h3: base.copyWith(fontSize: 16, fontWeight: FontWeight.w900),
          listBullet: base.copyWith(color: secondary),
          blockquote: base.copyWith(color: secondary),
          code: base.copyWith(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w700,
            backgroundColor: codeBg,
          ),
          codeblockDecoration: BoxDecoration(
            color: codeBg,
            borderRadius: HayPetRadius.smAll,
            border: Border.all(color: HayPetBorder.card(context)),
          ),
          codeblockPadding: const EdgeInsets.all(HayPetSpacing.sm),
          horizontalRuleDecoration: BoxDecoration(
            border:
                Border(top: BorderSide(color: HayPetBorder.divider(context))),
          ),
          pPadding: const EdgeInsets.only(bottom: HayPetSpacing.xs),
          listBulletPadding: const EdgeInsets.only(right: HayPetSpacing.sm),
        ),
      );
    });
  }
}

class _ToolCallChip extends StatelessWidget {
  const _ToolCallChip({required this.call});

  final AIToolCall call;

  @override
  Widget build(BuildContext context) {
    final success = call.status != 'error';
    return InkWell(
      borderRadius: HayPetRadius.fullAll,
      onTap: () => _showToolCallDetails(context, call),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: HayPetSpacing.sm,
          vertical: HayPetSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: success
              ? HayPetSemantic.success(context).withValues(alpha: 0.12)
              : HayPetSemantic.error(context).withValues(alpha: 0.12),
          borderRadius: HayPetRadius.fullAll,
          border: Border.all(
            color: success
                ? HayPetSemantic.success(context).withValues(alpha: 0.35)
                : HayPetSemantic.error(context).withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              success ? Icons.check_circle_outline : Icons.error_outline,
              size: HayPetIconSize.xs,
              color: success
                  ? HayPetSemantic.success(context)
                  : HayPetSemantic.error(context),
            ),
            const SizedBox(width: HayPetSpacing.xs),
            Text(
              call.name,
              style: TextStyle(
                color: HayPetText.primary(context),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (call.duration > 0) ...[
              const SizedBox(width: HayPetSpacing.xs),
              Text(
                '${call.duration}ms',
                style: TextStyle(
                  color: HayPetText.tertiary(context),
                  fontSize: 11,
                ),
              ),
            ],
            Icon(
              Icons.expand_more,
              size: 14,
              color: HayPetText.tertiary(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: HayPetSpacing.md),
        padding: const EdgeInsets.symmetric(
          horizontal: HayPetSpacing.md,
          vertical: HayPetSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: HayPetSurface.card(context),
          borderRadius: HayPetRadius.lgAll,
          border: Border.all(color: HayPetBorder.card(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: HayPetSpacing.sm),
            Text(
              '正在思考',
              style: TextStyle(color: HayPetText.secondary(context)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        HayPetSpacing.lg,
        HayPetSpacing.sm,
        HayPetSpacing.lg,
        MediaQuery.paddingOf(context).bottom + HayPetSpacing.md,
      ),
      decoration: BoxDecoration(
        color: HayPetSurface.header(context),
        border: Border(top: BorderSide(color: HayPetBorder.divider(context))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              enabled: !sending,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: TextStyle(color: HayPetText.primary(context)),
              decoration: InputDecoration(
                hintText: '问问体重、花费、事件或相册...',
                hintStyle: TextStyle(color: HayPetText.tertiary(context)),
                filled: true,
                fillColor: HayPetSurface.input(context),
                border: OutlineInputBorder(
                  borderRadius: HayPetRadius.fullAll,
                  borderSide: BorderSide(color: HayPetBorder.input(context)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: HayPetRadius.fullAll,
                  borderSide: BorderSide(color: HayPetBorder.input(context)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: HayPetRadius.fullAll,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: HayPetSpacing.lg,
                  vertical: HayPetSpacing.md,
                ),
              ),
            ),
          ),
          const SizedBox(width: HayPetSpacing.sm),
          Tooltip(
            message: '发送消息',
            child: FilledButton(
              onPressed: sending ? null : onSend,
              style: FilledButton.styleFrom(
                shape: const CircleBorder(),
                fixedSize: const Size(48, 48),
                padding: EdgeInsets.zero,
              ),
              child: const Icon(Icons.arrow_upward),
            ),
          ),
        ],
      ),
    );
  }
}

IconData _commandIcon(String name) {
  return switch (name) {
    'health' => Icons.health_and_safety_outlined,
    'weight' => Icons.monitor_weight_outlined,
    'expense' => Icons.payments_outlined,
    'task' => Icons.event_available_outlined,
    'photo' => Icons.photo_library_outlined,
    _ => Icons.auto_awesome,
  };
}
