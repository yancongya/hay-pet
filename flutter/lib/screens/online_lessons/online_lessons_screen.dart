import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../models/event_record.dart';
import '../../models/pet.dart';
import '../../models/photo.dart';
import '../../models/user_tag.dart';
import '../../providers/account_storage_providers.dart';
import '../../providers/event_providers.dart';
import '../../providers/lesson_shortcut_provider.dart';
import '../../providers/media_access_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/pet_providers.dart';
import '../../providers/photo_providers.dart';
import '../../providers/user_tag_providers.dart';
import '../../services/lesson_alarm_service.dart';
import '../../services/lesson_schedule_store.dart';
import '../../services/media_access_service.dart';
import '../../services/media_use.dart';
import '../../theme/tokens.dart';
import '../../utils/user_facing_error.dart';
import '../../widgets/common/app_empty.dart';
import '../../widgets/common/preference_group.dart';
import '../../widgets/lesson_schedule_countdown.dart';

/// Home owns one runtime while the lesson page is a real, disposable route.
/// The retained State alone owns the player, timers and account-bound media use.
/// The route mounts only its view; there is no second player/view in the tab tree.
class OnlineLessonsRuntime extends ValueNotifier<Widget?> {
  OnlineLessonsRuntime() : super(null);

  BuildContext? _routeContext;
  SessionState? _viewSession;
  String? _viewPetId;
  bool _disposed = false;

  BuildContext? get _visibleContext =>
      _routeContext?.mounted == true ? _routeContext : null;

  void _attach(BuildContext context) => _routeContext = context;
  void _detach(BuildContext context) {
    if (identical(_routeContext, context)) _routeContext = null;
  }

  bool _matches(SessionState session, String? petId) =>
      identical(_viewSession, session) && _viewPetId == petId;

  void _publish(Widget view, SessionState session, String? petId) {
    if (_disposed) return;
    _viewSession = session;
    _viewPetId = petId;
    value = view;
  }

  @override
  void dispose() {
    _disposed = true;
    _routeContext = null;
    super.dispose();
  }
}

/// A normal Navigator subpage, not an additional destination in the bottom bar.
class OnlineLessonsPage extends ConsumerStatefulWidget {
  const OnlineLessonsPage({super.key, this.runtime});
  final OnlineLessonsRuntime? runtime;

  static Future<void> show(BuildContext context,
          {OnlineLessonsRuntime? runtime}) =>
      Navigator.of(context).push<void>(MaterialPageRoute(
        settings: const RouteSettings(name: 'online-lessons'),
        builder: (_) => OnlineLessonsPage(runtime: runtime),
      ));

  @override
  ConsumerState<OnlineLessonsPage> createState() => _OnlineLessonsPageState();
}

class _OnlineLessonsPageState extends ConsumerState<OnlineLessonsPage> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.runtime?._attach(context);
  }

  @override
  void dispose() {
    widget.runtime?._detach(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final runtime = widget.runtime;
    final session = ref.watch(sessionProvider);
    final petId =
        ref.watch(petStateProvider.select((state) => state.activePet?.id));
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && mounted) {
          final petId = ref.read(petStateProvider).activePet?.id;
          if (petId != null) {
            ref.invalidate(lessonShortcutScheduleProvider(petId));
          }
        }
      },
      child: Scaffold(
        backgroundColor: HayPetSurface.scaffold(context),
        appBar: AppBar(
          leading: const BackButton(key: ValueKey('lesson-route-back')),
          title: Text(
              Localizations.of<AppLocalizations>(context, AppLocalizations)
                      ?.lessonToolTitle ??
                  '语音训练 / 网课'),
        ),
        body: SafeArea(
          top: false,
          child: runtime == null
              ? const OnlineLessonsScreen()
              : ValueListenableBuilder<Widget?>(
                  valueListenable: runtime,
                  builder: (_, view, __) =>
                      runtime._matches(session, petId) && view != null
                          ? view
                          : const Center(child: CircularProgressIndicator()),
                ),
        ),
      ),
    );
  }
}

class OnlineLessonsScreen extends ConsumerStatefulWidget {
  const OnlineLessonsScreen({super.key, this.player, this.runtime});

  final AudioPlayer? player;
  final OnlineLessonsRuntime? runtime;

  @override
  ConsumerState<OnlineLessonsScreen> createState() =>
      _OnlineLessonsScreenState();
}

class _OnlineLessonsScreenState extends ConsumerState<OnlineLessonsScreen> {
  static const int _maxAudioBytes = 100 * 1024 * 1024;

  late final AudioPlayer _player = widget.player ?? AudioPlayer();
  StreamSubscription<PlayerState>? _playerStateSubscription;
  String? _loadedPetId;
  PetPhoto? _activeAudio;
  int _loopCount = 1;
  int _timerMinutes = 10;
  DateTime? _startedAt;
  int _completedLoops = 0;
  bool _uploading = false;
  final Set<String> _selectedLessonTagIds = {};
  Timer? _scheduleTimer;
  Timer? _countdownTimer;
  DateTime? _scheduledAt;
  String? _scheduledAudioId;
  bool _committingBackgroundResult = false;
  MediaAccessService? _playbackMedia;
  MediaUse? _playbackUse;
  Future<void> _playerOperations = Future<void>.value();
  EventNotifier? _playbackNotifier;
  PetPhoto? _playingAudio;
  String? _playbackPetId;
  Timer? _playbackTimer;
  int _playbackGeneration = 0;
  bool _startingPlayback = false;
  bool _handlingLoop = false;
  bool _recoveringPlayback = false;
  DateTime? _lastPlaybackRenewal;

  @override
  void initState() {
    super.initState();
    ref.listenManual(mediaAccessProvider, (_, __) {
      unawaited(_discardPlayback());
      _scheduleTimer?.cancel();
      _countdownTimer?.cancel();
      if (mounted) {
        setState(() {
          _activeAudio = null;
          _loadedPetId = null;
          _scheduledAt = null;
          _scheduledAudioId = null;
        });
      }
    });
    _restoreLocalSchedule();
  }

  @override
  void dispose() {
    _scheduleTimer?.cancel();
    _countdownTimer?.cancel();
    unawaited(_discardPlayback(dispose: true));
    super.dispose();
  }

  // The runtime host may be offstage, but dialogs and visible feedback are
  // anchored to the lesson's actual route when it is open.
  BuildContext get _interactionContext =>
      widget.runtime?._visibleContext ?? context;

  @override
  Widget build(BuildContext context) {
    final content = _buildContent(context);
    final runtime = widget.runtime;
    if (runtime == null) return content;
    // Do not publish an old pet/account view after a session replacement.
    final session = ref.watch(sessionProvider);
    final petId =
        ref.watch(petStateProvider.select((state) => state.activePet?.id));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          identical(widget.runtime, runtime) &&
          identical(ref.read(sessionProvider), session) &&
          ref.read(petStateProvider).activePet?.id == petId) {
        runtime._publish(content, session, petId);
      }
    });
    return const SizedBox.shrink();
  }

  Widget _buildContent(BuildContext context) {
    final pet = ref.watch(petStateProvider).activePet;
    ref.listen(petStateProvider.select((state) => state.activePet?.id),
        (_, next) {
      if (next != _playbackPetId) unawaited(_discardPlayback());
      if (mounted && next != _loadedPetId) {
        // Keep the persisted/native schedule intact; only detach this pet's
        // local timer and visible selection until the matching pet is restored.
        _scheduleTimer?.cancel();
        _countdownTimer?.cancel();
        setState(() {
          _activeAudio = null;
          _scheduledAt = null;
          _scheduledAudioId = null;
          _selectedLessonTagIds.clear();
        });
      }
    });
    final photoState = ref.watch(photoStateProvider);
    final eventState = ref.watch(eventStateProvider);
    final lessonTags = ref.watch(
      userTagsByScopeProvider(UserTagScope.onlineLesson),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPhotoState();
      _commitBackgroundPlaybackResult();
    });

    if (pet == null) {
      return const AppEmpty(
        icon: Icons.school_outlined,
        title: '先选择一只宠物，再打开网课。',
      );
    }

    final audioItems = photoState.photos
        .where((item) =>
            item.petId == pet.id &&
            item.isAudio &&
            item.category == 'course_audio')
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final lessonEvents = eventState.records
        .where((item) =>
            item.petId == pet.id && item.recordType == 'online_lesson')
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final totalSeconds = lessonEvents.fold<int>(
      0,
      (sum, item) =>
          sum + ((item.metadata['played_seconds'] as num?)?.round() ?? 0),
    );
    final activeDays = lessonEvents
        .map((item) =>
            item.date.length >= 10 ? item.date.substring(0, 10) : item.date)
        .toSet()
        .length;
    if (_activeAudio == null && _scheduledAudioId != null) {
      final scheduled =
          audioItems.where((item) => item.id == _scheduledAudioId).firstOrNull;
      if (scheduled != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _activeAudio = scheduled);
        });
      }
    }

    return ListView(
      padding: HayPetTabLayout.scrollPadding,
      children: [
        _LessonHero(
          petName: pet.name,
          uploading: _uploading,
          onUpload: _pickAndUploadAudio,
        ),
        const SizedBox(height: HayPetSpacing.md),
        _LessonShortcutPreference(pet: pet),
        const SizedBox(height: HayPetSpacing.md),
        Row(
          children: [
            Text('网课标签', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            TextButton.icon(
              key: const ValueKey('lesson-tag-manage'),
              onPressed: _showLessonTagManager,
              icon: const Icon(Icons.settings_outlined, size: 18),
              label: const Text('管理'),
            ),
          ],
        ),
        if (lessonTags.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in lessonTags)
                FilterChip(
                  label: Text(tag.name),
                  labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: _selectedLessonTagIds.contains(tag.id)
                            ? Theme.of(context).colorScheme.onPrimaryContainer
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                  selected: _selectedLessonTagIds.contains(tag.id),
                  onSelected: (selected) => setState(() {
                    selected
                        ? _selectedLessonTagIds.add(tag.id)
                        : _selectedLessonTagIds.remove(tag.id);
                  }),
                ),
            ],
          ),
          const SizedBox(height: HayPetSpacing.md),
        ],
        _StatsRow(
          audioCount: audioItems.length,
          playCount: lessonEvents.length,
          minutes: (totalSeconds / 60).round(),
          activeDays: activeDays,
        ),
        const SizedBox(height: HayPetSpacing.md),
        if (_activeAudio != null)
          _PlayerCard(
            audio: _activeAudio!,
            loopCount: _loopCount,
            timerMinutes: _timerMinutes,
            onLoopChanged: (value) => setState(() => _loopCount = value),
            onTimerChanged: (value) => setState(() => _timerMinutes = value),
            onPlay: _startPlayback,
            onStop: () => _commitPlayback(completed: false, reason: 'manual'),
          ),
        if (_activeAudio != null) ...[
          const SizedBox(height: HayPetSpacing.sm),
          ListTile(
            tileColor: HayPetSurface.card(context),
            shape: RoundedRectangleBorder(borderRadius: HayPetRadius.lgAll),
            leading:
                _lessonCompactText(context) ? null : const Icon(Icons.alarm),
            title: Text(_scheduledAt == null
                ? '定时开始播放'
                : '计划：${_scheduledAt!.toLocal().toString().substring(0, 16)}'),
            subtitle: LessonScheduleCountdown(
              scheduledAt: _scheduledAt,
              supportsBackgroundPlayback:
                  LessonAlarmService.supportsBackgroundPlayback,
            ),
            trailing: _scheduledAt == null
                ? const Icon(Icons.chevron_right)
                : IconButton(
                    tooltip: '取消计划',
                    onPressed: _clearLocalSchedule,
                    icon: const Icon(Icons.close),
                  ),
            onTap: _scheduleLocalPlayback,
          ),
        ],
        if (_activeAudio != null) const SizedBox(height: HayPetSpacing.md),
        _Panel(
          title: '音频库',
          trailing: '${audioItems.length} 个音频',
          child: audioItems.isEmpty
              ? const AppEmpty(
                  icon: Icons.headphones_outlined,
                  title: '还没有网课音频',
                  description: '上传第一段音频，让小朋友开始练歌。',
                )
              : Column(
                  children: [
                    for (final item in audioItems) ...[
                      _AudioTile(
                        item: item,
                        selected: _activeAudio?.id == item.id,
                        onTap: () => _selectAudio(item),
                      ),
                      if (item != audioItems.last)
                        const Divider(height: 1, indent: 40),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: HayPetSpacing.md),
        _Panel(
          title: '最近播放',
          trailing: '${lessonEvents.length} 条记录',
          child: lessonEvents.isEmpty
              ? const AppEmpty(
                  icon: Icons.history_outlined,
                  title: '播放完成后会出现在这里',
                )
              : Column(
                  children: [
                    for (final item in lessonEvents.take(8)) ...[
                      _EventTile(item: item),
                      if (item != lessonEvents.take(8).last)
                        const Divider(height: 1, indent: 40),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _showLessonTagManager() async {
    final routeContext = _interactionContext;
    if (!routeContext.mounted) return;
    final nameController = TextEditingController();
    var busy = false;
    var sheetOpen = true;
    ModalRoute<dynamic>? sheetRoute;
    await showModalBottomSheet<void>(
      context: routeContext,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        sheetRoute = ModalRoute.of(sheetContext);
        return Consumer(
          builder: (context, sheetRef, _) {
            final tags = sheetRef.watch(
              userTagsByScopeProvider(UserTagScope.onlineLesson),
            );
            return StatefulBuilder(builder: (context, setSheetState) {
              Future<void> mutateTag(
                Future<void> Function(UserTagNotifier) mutate, {
                bool clearInput = false,
              }) async {
                if (busy || !sheetOpen) return;
                final notifier = sheetRef.read(userTagsProvider.notifier);
                bool isCurrent() =>
                    mounted &&
                    sheetOpen &&
                    context.mounted &&
                    identical(ref.read(userTagsProvider.notifier), notifier);
                setSheetState(() => busy = true);
                try {
                  await mutate(notifier);
                  if (!mounted || !isCurrent() || !routeContext.mounted) return;
                  if (clearInput) nameController.clear();
                  final warning = clearInput ? notifier.mutationWarning : null;
                  if (warning != null) {
                    ScaffoldMessenger.of(routeContext).showSnackBar(
                      SnackBar(content: Text(warning)),
                    );
                  }
                } catch (error) {
                  if (!mounted || !isCurrent() || !routeContext.mounted) return;
                  ScaffoldMessenger.of(routeContext).showSnackBar(
                    SnackBar(
                        content: Text(
                            userFacingError(error, fallback: '标签保存失败，请重试'))),
                  );
                } finally {
                  if (sheetOpen && context.mounted) {
                    setSheetState(() => busy = false);
                  }
                }
              }

              return SingleChildScrollView(
                  child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  MediaQuery.viewInsetsOf(context).bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('管理网课标签', style: HayPetTextStyles.title(context)),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final tag in tags)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: _lessonCompactText(context)
                                  ? null
                                  : CircleAvatar(
                                      backgroundColor: _tagColor(tag.color),
                                      child: const Icon(Icons.tag, size: 18),
                                    ),
                              title: Text(tag.name),
                              trailing: Wrap(
                                children: [
                                  IconButton(
                                    tooltip: '编辑',
                                    onPressed: busy
                                        ? null
                                        : () => mutateTag((notifier) =>
                                            _editLessonTag(tag, notifier)),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: '删除',
                                    onPressed: busy
                                        ? null
                                        : () => mutateTag((notifier) =>
                                            notifier.delete(tag.id)),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _LessonActionPair(
                      equal: false,
                      first: TextField(
                        controller: nameController,
                        enabled: !busy,
                        decoration: const InputDecoration(
                          labelText: '新标签名称',
                          prefixIcon: Icon(Icons.tag),
                        ),
                      ),
                      second: FilledButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final name = nameController.text.trim();
                                if (name.isEmpty) return;
                                await mutateTag((notifier) async {
                                  await notifier.create(
                                    UserTagDraft(
                                      scope: UserTagScope.onlineLesson,
                                      name: name,
                                      sort: tags.length * 10,
                                    ),
                                  );
                                }, clearInput: true);
                              },
                        child: const Text('添加'),
                      ),
                    ),
                  ],
                ),
              ));
            });
          },
        );
      },
    );
    sheetOpen = false;
    // Popped routes still render during their exit animation.
    await sheetRoute?.completed;
    nameController.dispose();
  }

  Future<void> _restoreLocalSchedule() async {
    final media = ref.read(mediaAccessProvider);
    await _commitBackgroundPlaybackResult();
    final schedule = await const LessonScheduleStore().load();
    if (!mounted ||
        !media.isCurrentSession ||
        schedule == null ||
        !_matchesAccount(schedule.account)) {
      return;
    }
    _loopCount = schedule.loopCount;
    _timerMinutes = schedule.timerMinutes;
    _scheduledAt = schedule.at;
    _scheduledAudioId = schedule.audioId;
    _armLocalSchedule();
    _startCountdown();
    if (mounted) setState(() {});
  }

  Future<void> _scheduleLocalPlayback() async {
    final routeContext = _interactionContext;
    if (_activeAudio == null || !routeContext.mounted) return;
    final media = ref.read(mediaAccessProvider);
    final audio = _activeAudio!;
    final account = _accountBinding();
    if (account == null) {
      _showPlaybackError();
      return;
    }
    final now = DateTime.now();
    final date = await showDatePicker(
      context: routeContext,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted || !routeContext.mounted) return;
    final time = await showTimePicker(
      context: routeContext,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(minutes: 1))),
    );
    if (time == null ||
        !mounted ||
        !routeContext.mounted ||
        !media.isCurrentSession ||
        !_matchesAccount(account)) {
      return;
    }
    final at =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!at.isAfter(DateTime.now())) return;
    final audioUrl = audio.url;
    await const LessonScheduleStore().save(
      LessonSchedule(
        at: at,
        audioId: audio.id,
        audioName: audio.name,
        audioUrl: audioUrl,
        loopCount: _loopCount,
        timerMinutes: _timerMinutes,
        account: account,
      ),
    );
    if (!mounted || !media.isCurrentSession || !_matchesAccount(account)) {
      return;
    }
    final scheduledInBackground = await LessonAlarmService.schedule(
      at: at,
      audioId: audio.id,
      audioName: audio.name,
      audioUrl: audioUrl,
      loopCount: _loopCount,
      timerMinutes: _timerMinutes,
      account: account,
    );
    if (!mounted || !media.isCurrentSession || !_matchesAccount(account)) {
      return;
    }
    setState(() {
      _scheduledAt = at;
      _scheduledAudioId = audio.id;
    });
    _armLocalSchedule();
    _startCountdown();
    ref.invalidate(lessonShortcutScheduleProvider(account.petId));
    if (!scheduledInBackground &&
        LessonAlarmService.supportsBackgroundPlayback &&
        mounted) {
      ScaffoldMessenger.of(_interactionContext).showSnackBar(
        const SnackBar(content: Text('系统闹钟创建失败，请检查精确闹钟权限')),
      );
    }
  }

  Future<void> _commitBackgroundPlaybackResult() async {
    if (_committingBackgroundResult ||
        ref.read(petStateProvider).activePet == null) {
      return;
    }
    _committingBackgroundResult = true;
    const store = LessonPlaybackResultStore();
    final media = ref.read(mediaAccessProvider);
    final notifier = ref.read(eventStateProvider.notifier);
    try {
      final result = await store.load();
      if (!mounted ||
          !media.isCurrentSession ||
          result == null ||
          !_matchesAccount(result.account)) {
        return;
      }
      if (result.playedSeconds == 0) {
        await store.clear();
        if (mounted && media.isCurrentSession) _showPlaybackError();
        return;
      }
      await notifier.addRecord(
        EventDraft(
          recordType: 'online_lesson',
          description:
              '定时播放《${result.audioName}》${(result.playedSeconds / 60).round().clamp(1, 1440)} 分钟',
          date: result.startedAt.toIso8601String(),
          notes: result.completed ? '网课后台定时播放完成' : '网课后台播放中止',
          metadata: {
            'audio_id': result.audioId,
            'audio_name': result.audioName,
            'played_seconds': result.playedSeconds,
            'loop_count': result.completedLoops,
            'completed': result.completed,
            'stopped_reason': 'background_schedule',
          },
        ),
      );
      if (mounted && media.isCurrentSession) await store.clear();
    } catch (_) {
      // Keep the result for a later retry instead of silently losing history.
    } finally {
      _committingBackgroundResult = false;
    }
  }

  void _armLocalSchedule() {
    _scheduleTimer?.cancel();
    final at = _scheduledAt;
    if (at == null) return;
    if (LessonAlarmService.supportsBackgroundPlayback) return;
    _scheduleTimer = Timer(at.difference(DateTime.now()), () async {
      if (_activeAudio?.id != _scheduledAudioId) return;
      await _startPlayback();
      await _clearLocalSchedule();
    });
  }

  Future<void> _clearLocalSchedule() async {
    _scheduleTimer?.cancel();
    _countdownTimer?.cancel();
    await LessonAlarmService.cancel();
    await const LessonScheduleStore().clear();
    if (mounted) {
      final petId = ref.read(petStateProvider).activePet?.id;
      if (petId != null) ref.invalidate(lessonShortcutScheduleProvider(petId));
      setState(() {
        _scheduledAt = null;
        _scheduledAudioId = null;
      });
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    if (_scheduledAt == null) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final at = _scheduledAt;
      if (at == null || !at.isAfter(DateTime.now())) {
        _countdownTimer?.cancel();
        final petId = ref.read(petStateProvider).activePet?.id;
        if (petId != null) {
          ref.invalidate(lessonShortcutScheduleProvider(petId));
        }
      }
      setState(() {});
    });
  }

  Future<void> _editLessonTag(UserTag tag, UserTagNotifier notifier) async {
    final routeContext = _interactionContext;
    if (!routeContext.mounted) return;
    final controller = TextEditingController(text: tag.name);
    var saving = false;
    var completed = false;
    bool isCurrent() =>
        mounted && identical(ref.read(userTagsProvider.notifier), notifier);
    final route = DialogRoute<void>(
      context: routeContext,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('编辑标签'),
          content: TextField(
              controller: controller, autofocus: true, enabled: !saving),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final name = controller.text.trim();
                      if (saving || name.isEmpty || !isCurrent()) return;
                      setDialogState(() => saving = true);
                      try {
                        await notifier.update(
                          tag.id,
                          UserTagDraft(
                            scope: tag.scope,
                            name: name,
                            icon: tag.icon,
                            color: tag.color,
                            sort: tag.sort,
                            enabled: tag.enabled,
                          ),
                        );
                        if (isCurrent() && dialogContext.mounted) {
                          completed = true;
                          Navigator.pop(dialogContext);
                        }
                      } catch (error) {
                        if (!mounted ||
                            !isCurrent() ||
                            !dialogContext.mounted) {
                          return;
                        }
                        ScaffoldMessenger.of(_interactionContext).showSnackBar(
                          SnackBar(
                              content: Text(userFacingError(error,
                                  fallback: '标签保存失败，请重试'))),
                        );
                      } finally {
                        if (!completed && dialogContext.mounted) {
                          setDialogState(() => saving = false);
                        }
                      }
                    },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    await Navigator.of(routeContext).push(route);
    await route.completed;
    controller.dispose();
  }

  void _syncPhotoState() {
    if (!mounted) return;
    final petId = ref.read(petStateProvider).activePet?.id;
    if (petId == null || petId == _loadedPetId) return;
    _loadedPetId = petId;
    ref.read(photoStateProvider.notifier).load(petId);
    unawaited(_restoreLocalSchedule());
  }

  Future<void> _pickAndUploadAudio() async {
    if (_uploading) return;
    final petId = ref.read(petStateProvider).activePet?.id;
    if (petId == null) return;
    final repository = ref.read(photoRepositoryProvider);
    final notifier = ref.read(photoStateProvider.notifier);
    final media = ref.read(mediaAccessProvider);
    bool isCurrent() =>
        mounted &&
        media.isCurrentSession &&
        identical(ref.read(mediaAccessProvider), media) &&
        identical(ref.read(photoStateProvider.notifier), notifier) &&
        ref.read(petStateProvider).activePet?.id == petId;
    setState(() => _uploading = true);
    MediaUse? use;
    try {
      use = await media.beginUse(MediaUseKind.draft);
      await use.run(() async {
        if (!isCurrent()) return;
        final result = await FilePicker.platform.pickFiles(
          type: FileType.audio,
          withData: true,
        );
        final file =
            result == null || result.files.isEmpty ? null : result.files.first;
        final bytes = file?.bytes;
        if (file == null || bytes == null || !isCurrent()) return;
        if (file.size > _maxAudioBytes) {
          if (!mounted) return;
          ScaffoldMessenger.of(_interactionContext).showSnackBar(
            const SnackBar(content: Text('音频不能超过 100 MB')),
          );
          return;
        }

        final uploaded = await repository.uploadMedia(
          petId,
          filename: file.name,
          bytes: bytes,
        );
        if (!isCurrent()) return;
        final photo = PetPhoto(
          id: '',
          petId: petId,
          name: (uploaded['name'] as String?) ?? file.name,
          url: (uploaded['url'] as String?) ?? '',
          type: 'audio',
          source: 'course',
          category: 'course_audio',
          tags: _selectedLessonTagIds.toList(),
          mimeType: uploaded['mime_type'] as String?,
          sizeBytes: uploaded['size_bytes'] as int?,
          storageKey: uploaded['storage_key'] as String?,
          metadata: const {'origin': 'online_lessons'},
          createdAt: DateTime.now(),
        );
        final created = await notifier.addPhoto(photo);
        if (!mounted || !isCurrent() || created == null) return;
        _selectAudio(created);
        final warning = ref.read(photoStateProvider).error;
        if (warning != null) {
          ScaffoldMessenger.of(_interactionContext)
              .showSnackBar(SnackBar(content: Text(warning)));
        }
      });
    } catch (error) {
      if (!mounted || !isCurrent()) return;
      ScaffoldMessenger.of(_interactionContext).showSnackBar(SnackBar(
        content: Text(userFacingError(error, fallback: '音频上传失败，请检查网络后重试')),
      ));
    } finally {
      try {
        await use?.close();
      } finally {
        if (mounted) setState(() => _uploading = false);
      }
    }
  }

  void _selectAudio(PetPhoto audio) {
    if (_activeAudio?.id != audio.id || _activeAudio?.url != audio.url) {
      unawaited(_commitPlayback(completed: false, reason: 'changed'));
    }
    setState(() => _activeAudio = audio);
  }

  Future<void> _startPlayback() async {
    final audio = _activeAudio;
    if (audio == null || _startingPlayback) return;
    if (_startedAt != null && _playingAudio?.id == audio.id) return;
    final media = ref.read(mediaAccessProvider);
    final notifier = ref.read(eventStateProvider.notifier);
    final petId = ref.read(petStateProvider).activePet?.id;
    if (petId == null || audio.petId != petId) return;
    if (audio.url.startsWith('memory://') || audio.url.startsWith('local://')) {
      ScaffoldMessenger.of(_interactionContext).showSnackBar(
        const SnackBar(content: Text('本地预览音频暂不支持播放，请使用真实账号上传后播放')),
      );
      return;
    }
    final stopped = _commitPlayback(completed: false, reason: 'changed');
    final generation = ++_playbackGeneration;
    bool current() =>
        mounted &&
        media.isCurrentSession &&
        generation == _playbackGeneration &&
        identical(ref.read(mediaAccessProvider), media) &&
        ref.read(petStateProvider).activePet?.id == petId &&
        identical(ref.read(eventStateProvider.notifier), notifier);
    _startingPlayback = true;
    MediaUse? use;
    var attached = false;
    var retained = false;
    try {
      await stopped;
      if (!current()) return;
      use = await media.beginUse(MediaUseKind.playback, sources: [audio.url]);
      if (!current()) return;
      final url = await use.run(() => media.readUrl(audio.url));
      if (!current()) return;
      await _withPlayer(() async {
        if (!current()) return;
        await _stopPlayer();
        if (!current()) return;
        _playbackUse = use;
        attached = true;
        await _player.setUrl(url);
      });
      if (!current()) return;
      _playbackMedia = media;
      _playbackNotifier = notifier;
      _playbackPetId = petId;
      _playingAudio = audio;
      _completedLoops = 0;
      _lastPlaybackRenewal = null;
      _startedAt = DateTime.now();
      _playerStateSubscription = _player.playerStateStream.listen((state) {
        if (current() &&
            !_recoveringPlayback &&
            state.processingState == ProcessingState.completed) {
          unawaited(_handleCompletedLoop());
        }
      }, onError: (Object _) => unawaited(_recoverPlayback(generation)));
      unawaited(_play(generation));
      _playbackTimer?.cancel();
      if (_timerMinutes > 0) {
        _playbackTimer = Timer(Duration(minutes: _timerMinutes), () {
          if (current()) {
            unawaited(_commitPlayback(completed: false, reason: 'timer'));
          }
        });
      }
      retained = true;
    } catch (_) {
      if (current()) {
        _showPlaybackError();
        await _discardPlayback();
      }
    } finally {
      if (!attached) {
        await use?.close();
      } else if (!retained) {
        try {
          await _withPlayer(() async {
            if (identical(_playbackUse, use)) await _stopPlayer();
          });
        } catch (_) {
          if (current()) _showPlaybackError();
        }
      }
      if (generation == _playbackGeneration) _startingPlayback = false;
    }
  }

  Future<void> _handleCompletedLoop() async {
    if (_handlingLoop || _startedAt == null || !_currentPlayback) return;
    _handlingLoop = true;
    final generation = _playbackGeneration;
    try {
      _completedLoops += 1;
      if (_completedLoops < _loopCount) {
        await _withPlayer(() async {
          if (_currentPlayback && generation == _playbackGeneration) {
            await _player.seek(Duration.zero);
          }
        });
        if (_currentPlayback && generation == _playbackGeneration) {
          unawaited(_play(generation));
        }
      } else {
        await _commitPlayback(completed: true, reason: 'completed');
      }
    } catch (_) {
      await _recoverPlayback(generation);
    } finally {
      if (generation == _playbackGeneration) _handlingLoop = false;
    }
  }

  Future<void> _commitPlayback({
    required bool completed,
    required String reason,
  }) async {
    final audio = _playingAudio;
    final startedAt = _startedAt;
    final media = _playbackMedia;
    final notifier = _playbackNotifier;
    final petId = _playbackPetId;
    if (audio == null ||
        startedAt == null ||
        !_currentPlayback ||
        notifier == null) {
      await _discardPlayback();
      return;
    }
    final completedLoops = _completedLoops;
    final tagIds = _selectedLessonTagIds.toList();
    final playedSeconds =
        DateTime.now().difference(startedAt).inSeconds.clamp(1, 86400);
    await _discardPlayback();
    if (!mounted ||
        media?.isCurrentSession != true ||
        ref.read(petStateProvider).activePet?.id != petId ||
        !identical(ref.read(eventStateProvider.notifier), notifier)) {
      return;
    }
    try {
      await notifier.addRecord(
        EventDraft(
          recordType: 'online_lesson',
          description:
              '播放《${audio.name}》${(playedSeconds / 60).round().clamp(1, 1440)} 分钟',
          date: startedAt.toIso8601String(),
          notes: completed ? '网课播放完成' : '网课播放中止',
          metadata: {
            'audio_id': audio.id,
            'audio_name': audio.name,
            'played_seconds': playedSeconds,
            'loop_count': completedLoops,
            'completed': completed,
            'stopped_reason': reason,
          },
          tagIds: tagIds,
        ),
      );
    } catch (_) {
      if (mounted && media!.isCurrentSession) {
        ScaffoldMessenger.of(_interactionContext)
            .showSnackBar(const SnackBar(content: Text('播放记录保存失败，请重试')));
      }
    }
  }

  bool get _currentPlayback =>
      mounted &&
      _playbackMedia?.isCurrentSession == true &&
      ref.read(petStateProvider).activePet?.id == _playbackPetId &&
      identical(ref.read(eventStateProvider.notifier), _playbackNotifier);

  Future<void> _play(int generation) async {
    if (!_currentPlayback || generation != _playbackGeneration) return;
    try {
      await _player.play();
    } catch (_) {
      await _recoverPlayback(generation);
    }
  }

  Future<void> _recoverPlayback(int generation) async {
    if (!_currentPlayback ||
        generation != _playbackGeneration ||
        _recoveringPlayback) {
      return;
    }
    final media = _playbackMedia!;
    final audio = _playingAudio!;
    final use = _playbackUse;
    if (use == null) return;
    _recoveringPlayback = true;
    try {
      if ((_lastPlaybackRenewal != null &&
              DateTime.now().difference(_lastPlaybackRenewal!) <
                  const Duration(seconds: 30)) ||
          !media.isPrivateMedia(audio.url)) {
        throw StateError('Playback failed');
      }
      _lastPlaybackRenewal = DateTime.now();
      await _withPlayer(() async {
        if (!_currentPlayback || generation != _playbackGeneration) return;
        final position = _player.position;
        final url =
            await use.run(() => media.readUrl(audio.url, refresh: true));
        if (!_currentPlayback || generation != _playbackGeneration) return;
        await _player.setUrl(url, initialPosition: position);
      });
      if (!_currentPlayback || generation != _playbackGeneration) return;
      _recoveringPlayback = false;
      unawaited(_play(generation));
    } catch (_) {
      if (_currentPlayback && generation == _playbackGeneration) {
        _showPlaybackError();
        await _commitPlayback(completed: false, reason: 'media_error');
      }
    } finally {
      if (generation == _playbackGeneration) _recoveringPlayback = false;
    }
  }

  Future<void> _withPlayer(Future<void> Function() action) {
    final operation = _playerOperations.then((_) => action());
    _playerOperations =
        operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  Future<void> _stopPlayer({bool dispose = false}) async {
    // Serialized with setUrl/seek so an old stop cannot unload a new source.
    if (dispose) {
      await _player.dispose();
    } else {
      await _player.stop();
    }
    final use = _playbackUse;
    _playbackUse = null;
    await use?.close();
  }

  Future<void> _discardPlayback({bool dispose = false}) {
    final media = _playbackMedia;
    final subscription = _playerStateSubscription;
    _playbackGeneration++;
    _startedAt = null;
    _playingAudio = null;
    _playbackMedia = null;
    _playbackNotifier = null;
    _playbackPetId = null;
    _startingPlayback = false;
    _handlingLoop = false;
    _recoveringPlayback = false;
    _playbackTimer?.cancel();
    _playerStateSubscription = null;
    return _withPlayer(() async {
      try {
        await subscription?.cancel();
      } finally {
        await _stopPlayer(dispose: dispose);
      }
    }).catchError((Object _) {
      if (mounted && media?.isCurrentSession == true) _showPlaybackError();
    });
  }

  void _showPlaybackError() {
    if (mounted) {
      ScaffoldMessenger.of(_interactionContext).showSnackBar(
          const SnackBar(content: Text('音频无法读取或播放，请检查登录状态和文件后重试')));
    }
  }

  LessonAccountBinding? _accountBinding() {
    final session = ref.read(sessionProvider);
    final petId = ref.read(petStateProvider).activePet?.id;
    if (!session.isReal ||
        session.accountUserId == null ||
        session.token == null ||
        petId == null) {
      return null;
    }
    return LessonAccountBinding(
        backendUrl: ref.read(accountApiClientProvider).baseUrl,
        userId: session.accountUserId!,
        petId: petId,
        sessionFingerprint: LessonAccountBinding.fingerprint(session.token!));
  }

  bool _matchesAccount(LessonAccountBinding? account) {
    final session = ref.read(sessionProvider);
    return account?.matches(
            backendUrl: ref.read(accountApiClientProvider).baseUrl,
            userId: session.accountUserId,
            petId: ref.read(petStateProvider).activePet?.id,
            token: session.token) ??
        false;
  }
}

class _LessonHero extends StatelessWidget {
  const _LessonHero({
    required this.petName,
    required this.uploading,
    required this.onUpload,
  });

  final String petName;
  final bool uploading;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('音频训练',
            style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('网课', style: HayPetTextStyles.title(context)),
        const SizedBox(height: 6),
        Text('$petName 的学唱音频、循环播放和播放记录。',
            style: TextStyle(color: HayPetText.secondary(context))),
      ],
    );
    final button = FilledButton.icon(
      onPressed: uploading ? null : onUpload,
      icon: const Icon(Icons.upload_file),
      label: Text(uploading ? '上传中' : '上传音频'),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: LayoutBuilder(builder: (context, constraints) {
          if (largeText && constraints.maxWidth < 420) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [title, const SizedBox(height: 12), button]);
          }
          return Row(children: [
            Expanded(child: title),
            const SizedBox(width: 8),
            button
          ]);
        }),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.audioCount,
    required this.playCount,
    required this.minutes,
    required this.activeDays,
  });

  final int audioCount;
  final int playCount;
  final int minutes;
  final int activeDays;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _StatCard(
          icon: Icons.library_music_outlined,
          value: '$audioCount',
          label: '音频'),
      _StatCard(
          icon: Icons.play_circle_outline, value: '$playCount', label: '播放'),
      _StatCard(icon: Icons.timer_outlined, value: '$minutes', label: '分钟'),
      _StatCard(
          icon: Icons.local_fire_department_outlined,
          value: '$activeDays',
          label: '打卡天数'),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final cols = constraints.maxWidth < 400 || scale > 1.5 ? 2 : 4;
      final width =
          (constraints.maxWidth - (cols - 1) * HayPetSpacing.sm) / cols;
      return Wrap(
          spacing: HayPetSpacing.sm,
          runSpacing: HayPetSpacing.sm,
          children: [
            for (final card in cards) SizedBox(width: width, child: card)
          ]);
    });
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 6),
            Text(value, style: HayPetTextStyles.title(context)),
            Text(label,
                style: TextStyle(
                    color: HayPetText.secondary(context), fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.audio,
    required this.loopCount,
    required this.timerMinutes,
    required this.onLoopChanged,
    required this.onTimerChanged,
    required this.onPlay,
    required this.onStop,
  });

  final PetPhoto audio;
  final int loopCount;
  final int timerMinutes;
  final ValueChanged<int> onLoopChanged;
  final ValueChanged<int> onTimerChanged;
  final VoidCallback onPlay;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(audio.name, style: HayPetTextStyles.title(context)),
          const SizedBox(height: 12),
          _LessonActionPair(
            first: _NumberField(
                label: '循环次数', value: loopCount, onChanged: onLoopChanged),
            second: _NumberField(
                label: '定时关闭', value: timerMinutes, onChanged: onTimerChanged),
          ),
          const SizedBox(height: 12),
          _LessonActionPair(
            first: FilledButton.icon(
                onPressed: onPlay,
                icon: const Icon(Icons.play_arrow),
                label: const Text('开始播放')),
            second: FilledButton.tonalIcon(
                onPressed: onStop,
                icon: const Icon(Icons.stop),
                label: const Text('记录停止')),
          ),
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField(
      {required this.label, required this.value, required this.onChanged});

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: '$value',
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
          labelText: label, suffixText: label == '定时关闭' ? '分钟' : '次'),
      onChanged: (text) => onChanged(int.tryParse(text) ?? 1),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(
      {required this.title, required this.trailing, required this.child});

  final String title;
  final String trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(title, style: HayPetTextStyles.title(context))),
              Text(trailing,
                  style: TextStyle(color: HayPetText.secondary(context))),
            ],
          ),
          const SizedBox(height: 12),
          Material(type: MaterialType.transparency, child: child),
        ],
      ),
    );
  }
}

class _AudioTile extends StatelessWidget {
  const _AudioTile(
      {required this.item, required this.selected, required this.onTap});

  final PetPhoto item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      selected: selected,
      selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: HayPetRadius.mdAll),
      trailing: selected
          ? Icon(Icons.check_rounded,
              color: Theme.of(context).colorScheme.primary)
          : null,
      leading: _lessonCompactText(context)
          ? null
          : Icon(Icons.headphones,
              color: Theme.of(context).colorScheme.primary),
      title: Text(item.name,
          maxLines: _lessonCompactText(context) ? 2 : 1,
          overflow: TextOverflow.ellipsis),
      subtitle: Text(item.sizeBytes == null
          ? '音频文件'
          : '${(item.sizeBytes! / 1024 / 1024).toStringAsFixed(1)} MB'),
    );
  }
}

class _EventTile extends ConsumerWidget {
  const _EventTile({required this.item});

  final EventRecord item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = {
      for (final tag in ref.watch(
        userTagsByScopeProvider(UserTagScope.onlineLesson),
      ))
        tag.id: tag,
    };
    final tagNames = item.tagIds
        .map((id) => tags[id]?.name ?? id)
        .where((name) => name.isNotEmpty)
        .join(' · ');
    final parsedDate = DateTime.tryParse(item.date);
    final displayDate = parsedDate == null
        ? item.date
        : DateFormat.yMd(Localizations.localeOf(context).toString())
            .add_Hm()
            .format(parsedDate.toLocal());
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: HayPetRadius.mdAll),
      leading: _lessonCompactText(context) ? null : const Icon(Icons.history),
      title: Text(item.description),
      subtitle:
          Text(tagNames.isEmpty ? displayDate : '$displayDate\n$tagNames'),
    );
  }
}

BoxDecoration _cardDecoration(BuildContext context) {
  return BoxDecoration(
    color: HayPetSurface.card(context),
    borderRadius: HayPetRadius.xlAll,
  );
}

Color _tagColor(String? value) {
  final hex = value?.replaceFirst('#', '');
  if (hex != null && hex.length == 6) {
    return Color(int.parse('FF$hex', radix: 16));
  }
  return const Color(0xFF64748B);
}

/// Device-local shortcut settings do not subscribe to or mutate playback state.
class _LessonShortcutPreference extends ConsumerWidget {
  const _LessonShortcutPreference({required this.pet});
  final Pet pet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final session = ref.watch(sessionProvider);
    final scope = ref.watch(accountStorageScopeProvider);
    final visible = ref.watch(lessonShortcutProvider(lessonShortcutKey(pet)));
    return HayPetPreferenceGroup(children: [
      HayPetPreferenceSwitch(
        key: const ValueKey('lesson-home-shortcut'),
        icon: Icons.home_outlined,
        title: l10n?.lessonShowOnHome ?? '首页网课快捷入口',
        summary: l10n?.lessonShowOnHomeHint ?? '仅显示或隐藏入口，不影响训练记录和定时播放。',
        value: visible.valueOrNull ?? pet.type == 'parrot',
        onChanged: !session.loading &&
                (session.isDemo || scope.isUsable) &&
                visible.hasValue
            ? (value) async {
                try {
                  await setLessonShortcut(ref, pet, value);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content:
                              Text(l10n?.lessonShortcutSaveFailed ?? '入口保存失败')),
                    );
                  }
                }
              }
            : null,
      ),
    ]);
  }
}

class _LessonActionPair extends StatelessWidget {
  const _LessonActionPair(
      {required this.first, required this.second, this.equal = true});
  final bool equal;
  final Widget first;
  final Widget second;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 340 &&
            MediaQuery.textScalerOf(context).scale(14) >= 21) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [first, const SizedBox(height: 10), second]);
        }
        return Row(children: [
          Expanded(child: first),
          const SizedBox(width: 10),
          Expanded(child: second)
        ]);
      });
}

bool _lessonCompactText(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 380 &&
    MediaQuery.textScalerOf(context).scale(14) >= 21;
