import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentIndex = 0;

  void _setIndex(int index) {
    setState(() => _currentIndex = index);
  }

  void _openPetProfiles() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PetProfileScreen()));
  }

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
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const RecordFormDialog(),
    );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loadError)),
      );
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
          .map(
            (photo) => photo.takenAt ?? photo.createdAt.toIso8601String(),
          ),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(currentError)),
      );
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
    final state = ref.watch(petStateProvider);
    final activePet = state.activePet;

    final pages = <Widget>[
      DashboardPage(
        pet: activePet,
        onCreatePet: _openPetProfiles,
        onViewDetails: () => _setIndex(1),
        onViewProfile: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const PetProfileScreen()));
        },
      ),
      DetailsScreen(onAddWeight: _openWeightComposer),
      const InsightsPlaceholder(),
      const OnlineLessonsScreen(),
      const PhotosScreen(),
    ];

    return Scaffold(
      backgroundColor: HayPetSurface.scaffold(context),
      extendBody: true,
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
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const AIChatScreen()));
              },
              onSettingsTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
            Expanded(
              child: IndexedStack(index: _currentIndex, children: pages),
            ),
          ],
        ),
      ),
      bottomNavigationBar: HayPetBottomBar(
        currentIndex: _currentIndex,
        onTabTap: _setIndex,
        onCenterTap: _openWeightComposer,
      ),
    );
  }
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
