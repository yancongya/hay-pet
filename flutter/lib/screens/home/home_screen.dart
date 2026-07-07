import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/pet_providers.dart';
import '../../providers/record_form_provider.dart';
import '../../models/record_type.dart';
import '../../theme/tokens.dart';
import '../ai/ai_chat_screen.dart';
import '../details_screen.dart';
import '../insights/insights_placeholder.dart';
import '../pet_profile/pet_profile_screen.dart';
import '../photos/photos_screen.dart';
import '../settings/settings_screen.dart';
import '../../widgets/shell_header.dart';
import '../../widgets/dashboard_page.dart';
import '../../widgets/hay_pet_bottom_bar.dart';
import '../../widgets/pet_picker_tile.dart';
import '../../widgets/record/record_form_dialog.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentIndex = 1;

  void _setIndex(int index) {
    setState(() => _currentIndex = index);
  }

  void _showComingSoon(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> _openPetPicker() async {
    final l10n = AppLocalizations.of(context);
    final state = ref.read(petStateProvider);
    final pets = state.pets;
    if (pets.isEmpty) {
      _showComingSoon(l10n.petCreateHint);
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
            Text(
              l10n.petSelect,
              style: HayPetTextStyles.title(context),
            ),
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
                _showComingSoon(l10n.petCreateHint);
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(petStateProvider);
    final activePet = state.activePet;

    final pages = <Widget>[
      DashboardPage(
        pet: activePet,
        onCreatePet: () => _showComingSoon(l10n.petCreateHint),
        onViewDetails: () => _setIndex(1),
        onViewProfile: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const PetProfileScreen(),
            ),
          );
        },
      ),
      DetailsScreen(onAddWeight: _openWeightComposer),
      const InsightsPlaceholder(),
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
              onReportTap: () => _showComingSoon(l10n.reportComingSoon),
              onAiTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AIChatScreen()),
                );
              },
              onSettingsTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SettingsScreen(),
                  ),
                );
              },
            ),
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: pages,
              ),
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
