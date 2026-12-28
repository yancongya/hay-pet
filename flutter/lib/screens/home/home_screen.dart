import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/event_providers.dart';
import '../../providers/expense_providers.dart';
import '../../providers/pet_config_provider.dart';
import '../../providers/pet_providers.dart';
import '../../providers/photo_providers.dart';
import '../../providers/record_form_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/weight_providers.dart';
import '../../models/record_type.dart';
import '../../theme/tokens.dart';
import '../../theme/appearance.dart';
import '../../utils/insights_metrics.dart';
import '../ai/ai_chat_screen.dart';
import '../details_screen.dart';
import '../insights/insights_placeholder.dart';
import '../online_lessons/online_lessons_screen.dart';
import '../pet_profile/pet_profile_screen.dart';
import '../photos/photos_screen.dart';
import '../reports/annual_report_story_screen.dart';
import '../settings/settings_screen.dart';
import '../../widgets/shell_header.dart';
import '../../widgets/dashboard_page.dart';
import '../../widgets/hay_pet_bottom_bar.dart';
import '../../widgets/pet_picker_tile.dart';
import '../../widgets/record/record_form_dialog.dart';

bool _sameReportSession(SessionState left, SessionState right) {
  if (left.mode != right.mode) return false;
  if (!left.isReal) {
    return left.token == right.token && left.demoName == right.demoName;
  }
  final leftHasAccount =
      left.accountUserId != null && left.accountBackend != null;
  final rightHasAccount =
      right.accountUserId != null && right.accountBackend != null;
  if (leftHasAccount && rightHasAccount) {
    return left.accountUserId == right.accountUserId &&
        left.accountBackend == right.accountBackend;
  }
  return left.token == right.token && left.authRevision == right.authRevision;
}

DateTime? _parseReportDate(String value) {
  final calendarDate = value.length >= 10 ? value.substring(0, 10) : value;
  return DateTime.tryParse(calendarDate);
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.lessonPlayer});

  /// Optional test/host player; production owns exactly one lesson runtime.
  final AudioPlayer? lessonPlayer;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const _swipeTabs = [0, 1, 2, 4];
  int _currentIndex = 0;
  OnlineLessonsRuntime? _lessonRuntimeValue;
  OnlineLessonsRuntime get _lessonRuntime =>
      _lessonRuntimeValue ??= OnlineLessonsRuntime();
  late final AnimationController _tabController;
  int? _transitionTarget;
  // Nullable backing fields also give already-mounted DEV instances safe
  // defaults if the VM hot-reloads this retained shell in place.
  int? _physicalDirectionValue;
  int? _transitionRevisionValue;
  bool? _draggingValue;
  bool? _settlingValue;
  bool? _committingValue;
  int get _physicalDirection => _physicalDirectionValue ?? 1;
  set _physicalDirection(int value) => _physicalDirectionValue = value;
  int get _transitionRevision => _transitionRevisionValue ?? 0;
  set _transitionRevision(int value) => _transitionRevisionValue = value;
  bool get _dragging => _draggingValue ?? false;
  set _dragging(bool value) => _draggingValue = value;
  bool get _settling => _settlingValue ?? false;
  set _settling(bool value) => _settlingValue = value;
  bool get _committing => _committingValue ?? false;
  set _committing(bool value) => _committingValue = value;

  int get _selectedIndex =>
      _committing ? _transitionTarget ?? _currentIndex : _currentIndex;

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      // Tab motion is gated explicitly by the device-local appearance setting.
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  @override
  void dispose() {
    _lessonRuntimeValue?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  int? _neighbor(double distance) {
    if (distance == 0) return null;
    final position = _swipeTabs.indexOf(_currentIndex);
    if (position < 0) return null;
    final forward = Directionality.of(context) == TextDirection.ltr
        ? distance < 0
        : distance > 0;
    final next = position + (forward ? 1 : -1);
    if (next < 0 || next >= _swipeTabs.length) return null;
    return _swipeTabs[next];
  }

  void _beginDrag() {
    if (_settling || !_swipeTabs.contains(_currentIndex)) return;
    _dragging = true;
  }

  void _updateDrag(double distance, double width) {
    if (!_dragging ||
        width <= 0 ||
        !HayPetAppearance.tabMotionEnabled(context)) {
      return;
    }
    final next = _neighbor(distance);
    if (next != _transitionTarget) {
      setState(() {
        _transitionTarget = next;
        _physicalDirection = distance < 0 ? 1 : -1;
      });
    }
    _tabController.value =
        next == null ? 0 : (distance.abs() / width).clamp(0.0, 1.0);
  }

  void _endDrag(double distance, double width, double velocity) {
    if (!_dragging) return;
    _dragging = false;
    final travelled = distance.abs();
    final threshold = (width * .2).clamp(56.0, 96.0);
    final deliberateFling = travelled >= 40 &&
        velocity.abs() >= 550 &&
        velocity.sign == distance.sign;
    final commit = (travelled >= threshold || deliberateFling) &&
        _neighbor(distance) != null;
    if (!HayPetAppearance.tabMotionEnabled(context)) {
      if (commit) _setIndex(_neighbor(distance)!, animate: false);
      return;
    }
    if (_transitionTarget != null) _settle(commit: commit);
  }

  void _cancelDrag() {
    if (!_dragging) return;
    _dragging = false;
    if (_transitionTarget != null) _settle(commit: false);
  }

  void _resetMovement() {
    _transitionRevision++;
    _tabController.stop();
    _tabController.value = 0;
    _transitionTarget = null;
    _dragging = false;
    _settling = false;
    _committing = false;
  }

  Future<void> _settle({required bool commit}) async {
    final target = _transitionTarget;
    if (target == null) return;
    final revision = ++_transitionRevision;
    setState(() {
      _settling = true;
      _committing = commit;
    });
    final destination = commit ? 1.0 : 0.0;
    final remaining = (destination - _tabController.value).abs();
    final duration = Duration(
      milliseconds: (260 * remaining).round().clamp(90, 260),
    );
    try {
      await _tabController
          .animateTo(
            destination,
            duration: duration,
            curve: Curves.easeOutCubic,
          )
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted || revision != _transitionRevision) return;
    setState(() {
      if (commit) _currentIndex = target;
      _resetMovement();
    });
  }

  void _setIndex(int index, {bool animate = true}) {
    if (_settling && _committing && index == _transitionTarget) return;
    if (_currentIndex == index) {
      if (_transitionTarget != null) setState(_resetMovement);
      return;
    }
    final currentPosition = _swipeTabs.indexOf(_currentIndex);
    final nextPosition = _swipeTabs.indexOf(index);
    final shouldAnimate = animate &&
        currentPosition >= 0 &&
        nextPosition >= 0 &&
        HayPetAppearance.tabMotionEnabled(context);
    setState(() {
      _resetMovement();
      if (!shouldAnimate) {
        _currentIndex = index;
        return;
      }
      _transitionTarget = index;
      final direction = nextPosition > currentPosition ? 1 : -1;
      _physicalDirection = Directionality.of(context) == TextDirection.ltr
          ? direction
          : -direction;
    });
    if (shouldAnimate) _settle(commit: true);
  }

  Widget _retainedTabs(Map<int, Widget> pages) {
    return ClipRect(
      child: AnimatedBuilder(
        animation: _tabController,
        builder: (context, child) {
          final progress = _tabController.value;
          final moving = _transitionTarget != null;
          return Stack(
            fit: StackFit.expand,
            children: [
              for (final index in _swipeTabs)
                Positioned.fill(
                  key: ValueKey('retained-main-tab-$index'),
                  child: Offstage(
                    offstage:
                        index != _currentIndex && index != _transitionTarget,
                    child: IgnorePointer(
                      ignoring: moving || index != _currentIndex,
                      child: ExcludeSemantics(
                        excluding: index != _currentIndex,
                        child: FractionalTranslation(
                          key: ValueKey('main-tab-translation-$index'),
                          translation: Offset(
                            moving && index == _currentIndex
                                ? -_physicalDirection * progress
                                : index == _transitionTarget
                                    ? _physicalDirection * (1 - progress)
                                    : 0,
                            0,
                          ),
                          child: pages[index]!,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openLessons() =>
      OnlineLessonsPage.show(context, runtime: _lessonRuntime);

  Future<void> _openPetProfiles() => Navigator.of(context).push<void>(
        MaterialPageRoute(
            builder: (_) => PetProfileScreen(lessonRuntime: _lessonRuntime)),
      );

  Future<void> _openSettings() => Navigator.of(context).push<void>(
        MaterialPageRoute(
            builder: (_) => SettingsScreen(lessonRuntime: _lessonRuntime)),
      );

  Future<void> _openPetPicker() async {
    final state = ref.read(petStateProvider);
    final pets = state.pets;
    if (pets.isEmpty) {
      _openPetProfiles();
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(l10n.petSelect, style: HayPetTextStyles.title(context)),
            const SizedBox(height: HayPetSpacing.md),
            for (final pet in pets) ...[
              PetPickerTile(
                pet: pet,
                selected: pet.id == state.activePet?.id,
                onTap: () {
                  ref.read(petStateProvider.notifier).setActivePet(pet.id);
                  Navigator.of(context).pop();
                },
              ),
              const SizedBox(height: HayPetSpacing.sm),
            ],
            const SizedBox(height: HayPetSpacing.sm),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                _openPetProfiles();
              },
              icon: const Icon(Icons.add),
              label: Text(l10n.petAdd),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openWeightComposer() async {
    final pet = ref.read(petStateProvider).activePet;
    if (pet == null) {
      await _openPetPicker();
      return;
    }

    ref.read(recordFormProvider.notifier).openForm(RecordType.weight);
    await RecordFormDialog.show(context);
  }

  Future<void> _openAnnualReport() async {
    final pet = ref.read(petStateProvider).activePet;
    if (pet == null) {
      await _openPetPicker();
      return;
    }

    final petId = pet.id;
    final session = ref.read(sessionProvider);
    await Future.wait([
      ref.read(weightStateProvider.notifier).loadWeights(),
      ref.read(expenseStateProvider.notifier).loadExpenses(),
      ref.read(eventStateProvider.notifier).loadEvents(),
      ref.read(photoStateProvider.notifier).load(petId, forceRefresh: true),
    ]);
    if (!mounted || !_isAnnualReportRequestCurrent(petId, session)) return;

    var weightState = ref.read(weightStateProvider);
    var expenseState = ref.read(expenseStateProvider);
    var eventState = ref.read(eventStateProvider);
    var photoState = ref.read(photoStateProvider);
    final loadError = [
      weightState.error,
      expenseState.error,
      eventState.error,
      photoState.error,
    ].whereType<String>().firstOrNull;
    if (loadError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(loadError)));
      return;
    }
    if (photoState.petId != petId) return;

    final year = await _pickReportYear(
      weightYears: weightState.records
          .where((record) => record.petId == petId)
          .map((record) => record.date),
      expenseYears: expenseState.records
          .where((record) => record.petId == petId)
          .map((record) => record.date),
      eventYears: eventState.records
          .where((record) => record.petId == petId)
          .where((record) => !record.isCheckinTask && !record.isSystem)
          .map(
            (record) => record.isCheckinRecord
                ? record.checkinDate ?? record.date
                : record.date,
          ),
      photoYears: photoState.photos
          .where((photo) => photo.petId == petId && photo.type == 'image')
          .map((photo) => photo.takenAt ?? photo.createdAt.toIso8601String()),
    );
    if (year == null) return;
    if (!mounted || !_isAnnualReportRequestCurrent(petId, session)) return;

    final currentPet = ref.read(petStateProvider).activePet;
    if (currentPet == null || currentPet.id != petId) return;
    weightState = ref.read(weightStateProvider);
    expenseState = ref.read(expenseStateProvider);
    eventState = ref.read(eventStateProvider);
    photoState = ref.read(photoStateProvider);
    final currentError = [
      weightState.error,
      expenseState.error,
      eventState.error,
      photoState.error,
    ].whereType<String>().firstOrNull;
    if (photoState.petId != petId) return;
    if (currentError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(currentError)));
      return;
    }
    final petConfig = ref.read(petConfigProvider).config;
    final photos = photoState.photos.where((photo) {
      if (photo.petId != petId || photo.type != 'image') return false;
      final date = _parseReportDate(photo.takenAt ?? '') ?? photo.createdAt;
      return date.year == year;
    }).toList();

    final metrics = buildInsightMetrics(
      weightState: weightState,
      expenseState: expenseState,
      eventState: eventState,
      scope: InsightScope.year,
      focusDate: DateTime(year, 1, 1),
      pet: currentPet,
      petConfig: petConfig,
    );
    if (!mounted) return;
    await AnnualReportStoryScreen.show(
      context,
      pet: currentPet,
      metrics: metrics,
      year: year,
      photos: photos,
    );
  }

  bool _isAnnualReportRequestCurrent(String petId, SessionState session) {
    final currentPetId = ref.read(petStateProvider).activePet?.id;
    return currentPetId == petId &&
        _sameReportSession(session, ref.read(sessionProvider));
  }

  Future<int?> _pickReportYear({
    required Iterable<String> weightYears,
    required Iterable<String> expenseYears,
    required Iterable<String> eventYears,
    required Iterable<String> photoYears,
  }) async {
    final now = DateTime.now();
    final years = <int>{
      now.year,
      for (final dateText in [
        ...weightYears,
        ...expenseYears,
        ...eventYears,
        ...photoYears,
      ])
        if (_parseReportDate(dateText) case final date?) date.year,
    }.toList()
      ..sort((a, b) => b.compareTo(a));

    if (!mounted) return null;
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              18,
              8,
              18,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('生成年度报告', style: HayPetTextStyles.title(context)),
                const SizedBox(height: 6),
                Text(
                  '选择年份后，会按该年度的体重、花费、事件和相册记录生成报告。',
                  style: TextStyle(
                    color: HayPetText.secondary(context),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: HayPetSpacing.md),
                for (final year in years) ...[
                  _ReportYearTile(
                    year: year,
                    current: year == now.year,
                    onTap: () => Navigator.of(context).pop(year),
                  ),
                  const SizedBox(height: HayPetSpacing.sm),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_swipeTabs.contains(_currentIndex)) {
      _currentIndex = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openLessons();
      });
    }
    final state = ref.watch(petStateProvider);
    final activePet = state.activePet;

    final pages = <int, Widget>{
      0: DashboardPage(
        pet: activePet,
        onCreatePet: _openPetProfiles,
        onViewDetails: () => _setIndex(1),
        onViewProfile: _openPetProfiles,
        onOpenLessons: _openLessons,
      ),
      1: DetailsScreen(onAddWeight: _openWeightComposer),
      2: const InsightsPlaceholder(),
      4: const PhotosScreen(),
    };

    return PopScope(
      // Tabs are sibling destinations, not separate Navigator pages.
      // Committed Back returns to the start tab; Back from Home remains the
      // platform default. No second route stack or simulated gesture.
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIndex != 0) _setIndex(0, animate: false);
      },
      child: Scaffold(
        backgroundColor: HayPetSurface.scaffold(context),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              ShellHeader(
                pet: activePet,
                onPetTap: _openPetPicker,
                onReportTap: _openAnnualReport,
                onAiTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AIChatScreen()),
                  );
                },
                onSettingsTap: _openSettings,
              ),
              // This zero-size owner is not a main tab and never mounts the
              // lesson UI. The existing player/schedule lives here for Home's
              // lifetime; OnlineLessonsPage mounts the one actual view.
              Offstage(
                offstage: true,
                child: OnlineLessonsScreen(
                    runtime: _lessonRuntime, player: widget.lessonPlayer),
              ),
              Expanded(
                child: _HomeTabSwipe(
                  enabled: _swipeTabs.contains(_currentIndex) && !_settling,
                  onStart: _beginDrag,
                  onMove: _updateDrag,
                  onEnd: _endDrag,
                  onCancel: _cancelDrag,
                  child: _retainedTabs(pages),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: HayPetBottomBar(
          currentIndex: _selectedIndex,
          onTabTap: _setIndex,
          onCenterTap: _openWeightComposer,
        ),
      ),
    );
  }
}

/// Low-priority horizontal drag around the retained tab bodies. It reports
/// total physical travel, so both pages follow the finger. Vertical scroll,
/// child pan/drag gestures and platform edge Back still take precedence.
class _HomeTabSwipe extends StatefulWidget {
  const _HomeTabSwipe({
    required this.enabled,
    required this.onStart,
    required this.onMove,
    required this.onEnd,
    required this.onCancel,
    required this.child,
  });

  final bool enabled;
  final VoidCallback onStart;
  final void Function(double, double) onMove;
  final void Function(double, double, double) onEnd;
  final VoidCallback onCancel;
  final Widget child;

  @override
  State<_HomeTabSwipe> createState() => _HomeTabSwipeState();
}

class _HomeTabSwipeState extends State<_HomeTabSwipe> {
  double _distance = 0;

  @override
  Widget build(BuildContext context) {
    final systemInsets = MediaQuery.systemGestureInsetsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return RawGestureDetector(
          key: const ValueKey('home-tab-swipe-region'),
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          gestures: widget.enabled
              ? {
                  _TabDragRecognizer:
                      GestureRecognizerFactoryWithHandlers<_TabDragRecognizer>(
                    _TabDragRecognizer.new,
                    (recognizer) {
                      recognizer
                        ..width = width
                        ..leftInset = math.max(24.0, systemInsets.left)
                        ..rightInset = math.max(24.0, systemInsets.right)
                        ..gestureSettings =
                            MediaQuery.maybeGestureSettingsOf(context)
                        ..onlyAcceptDragOnThreshold = true
                        ..dragStartBehavior = DragStartBehavior.down
                        ..onStart = (_) {
                          recognizer.cancelled = false;
                          _distance = 0;
                          widget.onStart();
                        }
                        ..onUpdate = (details) {
                          _distance += details.primaryDelta ?? 0;
                          widget.onMove(_distance, width);
                        }
                        ..onCancel = () {
                          _distance = 0;
                          widget.onCancel();
                        }
                        ..onEnd = (details) {
                          final distance = _distance;
                          _distance = 0;
                          if (recognizer.cancelled) {
                            widget.onCancel();
                            return;
                          }
                          widget.onEnd(
                            distance,
                            width,
                            details.primaryVelocity ?? 0,
                          );
                        };
                    },
                  ),
                }
              : const {},
          child: widget.child,
        );
      },
    );
  }
}

/// The ordinary horizontal threshold is smaller than a chart's pan
/// threshold. Waiting past the latter lets child charts, horizontal date
/// rows and interactive media win instead of turning the surrounding page.
class _TabDragRecognizer extends HorizontalDragGestureRecognizer {
  double width = 0;
  double leftInset = 24;
  double rightInset = 24;
  bool cancelled = false;

  @override
  void handleEvent(PointerEvent event) {
    // Flutter ends an accepted drag on PointerCancel as well as PointerUp.
    // An interrupted pointer must never commit navigation.
    if (event is PointerCancelEvent) cancelled = true;
    super.handleEvent(event);
  }

  bool _inside(Offset point) =>
      point.dx >= leftInset && point.dx <= width - rightInset;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      _inside(event.localPosition) && super.isPointerAllowed(event);

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) =>
      _inside(event.localPosition) && super.isPointerPanZoomAllowed(event);

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved.abs() >
      computePanSlop(pointerDeviceKind, gestureSettings) + 1;
}

class _ReportYearTile extends StatelessWidget {
  const _ReportYearTile({
    required this.year,
    required this.current,
    required this.onTap,
  });

  final int year;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HayPetSurface.elevated(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: HayPetBorder.divider(context)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                color: HayPetText.primary(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '$year 年度小传',
                  style: TextStyle(
                    color: HayPetText.primary(context),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (current)
                Text(
                  '当前年',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: HayPetText.secondary(context)),
            ],
          ),
        ),
      ),
    );
  }
}
