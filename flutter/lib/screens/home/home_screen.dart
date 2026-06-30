import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pet.dart';
import '../../providers/pet_providers.dart';
import '../../providers/weight_providers.dart';
import '../../theme/theme.dart';
import '../../utils/weight_units.dart';
import '../../widgets/stat_card.dart';
import '../pet_profile/pet_profile_screen.dart';
import '../weight/weight_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentIndex = 0;

  final _pages = const [
    _HomeDashboard(),
    PetProfileScreen(),
    WeightScreen(),
    _PlaceholderPage(title: '洞察', icon: Icons.insights_outlined),
    _PlaceholderPage(title: '相册', icon: Icons.photo_library_outlined),
  ];

  void _setIndex(int index) {
    setState(() => _currentIndex = index);
  }

  void _showComingSoon(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> _openPetPicker() async {
    final state = ref.read(petStateProvider);
    final pets = state.pets;
    if (pets.isEmpty) {
      _setIndex(1);
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              '选择宠物',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            for (final pet in pets) ...[
              _PetPickerTile(
                pet: pet,
                selected: pet.id == state.activePet?.id,
                onTap: () {
                  ref.read(petStateProvider.notifier).setActivePet(pet.id);
                  Navigator.of(context).pop();
                  _setIndex(1);
                },
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                _setIndex(1);
              },
              icon: const Icon(Icons.add),
              label: const Text('添加宠物'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(petStateProvider);
    final activePet = state.activePet;

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _ShellHeader(
              pet: activePet,
              onPetTap: _openPetPicker,
              onReportTap: () => _setIndex(3),
              onAiTap: () => _showComingSoon('AI 入口暂未接入 Flutter'),
              onSettingsTap: () => _showComingSoon('设置页正在补齐'),
            ),
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: _pages,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: _FloatingBottomNav(
          currentIndex: _currentIndex,
          onChanged: _setIndex,
        ),
      ),
    );
  }
}

class _ShellHeader extends StatelessWidget {
  const _ShellHeader({
    required this.pet,
    required this.onPetTap,
    required this.onReportTap,
    required this.onAiTap,
    required this.onSettingsTap,
  });

  final Pet? pet;
  final VoidCallback onPetTap;
  final VoidCallback onReportTap;
  final VoidCallback onAiTap;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: HayPetColors.bg.withValues(alpha: 0.96),
        border: const Border(
          bottom: BorderSide(color: HayPetColors.border, width: 1.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onPetTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: HayPetColors.primaryBg,
                shape: BoxShape.circle,
                border: Border.all(color: HayPetColors.primary, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: _PetAvatar(pet: pet, size: 36),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: onPetTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hay!Pet',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pet?.name ?? '请选择一个宠物',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: HayPetColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
          ),
          _HeaderIconButton(
            icon: Icons.auto_awesome,
            onPressed: onReportTap,
            tooltip: '年报',
          ),
          const SizedBox(width: 6),
          _HeaderIconButton(
            icon: Icons.smart_toy_outlined,
            onPressed: onAiTap,
            tooltip: 'AI',
          ),
          const SizedBox(width: 6),
          _HeaderIconButton(
            icon: Icons.settings_outlined,
            onPressed: onSettingsTap,
            tooltip: '设置',
          ),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: HayPetColors.bgElevated,
              shape: BoxShape.circle,
              border: Border.all(color: HayPetColors.border, width: 1.5),
            ),
            child: Icon(icon, size: 18, color: HayPetColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _FloatingBottomNav extends StatelessWidget {
  const _FloatingBottomNav({
    required this.currentIndex,
    required this.onChanged,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;

  static const _items = [
    (Icons.home_outlined, Icons.home, '首页'),
    (Icons.folder_outlined, Icons.folder, '档案'),
    (Icons.monitor_weight_outlined, Icons.monitor_weight, '记录'),
    (Icons.insights_outlined, Icons.insights, '洞察'),
    (Icons.photo_library_outlined, Icons.photo_library, '相册'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: HayPetColors.bgElevated,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: HayPetColors.border, width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(255, 140, 66, 0.12),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(_items.length, (index) {
                final item = _items[index];
                final active = currentIndex == index;
                return Expanded(
                  child: _BottomNavItem(
                    icon: active ? item.$2 : item.$1,
                    label: item.$3,
                    active: active,
                    isPrimary: index == 2,
                    onTap: () => onChanged(index),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    required this.isPrimary,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = isPrimary ? HayPetColors.bgElevated : HayPetColors.primary;
    final iconColor = active || isPrimary ? activeColor : HayPetColors.textTertiary;
    final backgroundColor = isPrimary
        ? HayPetColors.primary
        : active
            ? HayPetColors.primaryBg
            : Colors.transparent;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: 48,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: isPrimary ? 22 : 20, color: iconColor),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: active || isPrimary
                      ? (isPrimary ? Colors.white : HayPetColors.primary)
                      : HayPetColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeDashboard extends ConsumerWidget {
  const _HomeDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final petState = ref.watch(petStateProvider);
    final weightState = ref.watch(weightStateProvider);
    final pet = petState.activePet;

    if (petState.loading && petState.pets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (pet == null) {
      return _EmptyPets(
        onCreate: () => ref.read(petStateProvider.notifier).addPet(
              const PetDraft(name: '新宠物'),
            ),
      );
    }

    final records = weightState.filteredRecords;
    final latestWeight = weightState.latestWeight;
    final change = weightState.change;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        _WelcomeBanner(pet: pet),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 720 ? 4 : 2;
            return GridView.count(
              crossAxisCount: columns,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: columns == 4 ? 1.4 : 1.6,
              children: [
                StatCard(
                  label: '最新体重',
                  value: latestWeight == null
                      ? '--'
                      : formatWeight(latestWeight, weightState.unit),
                  icon: Icons.monitor_weight,
                  color: HayPetColors.success,
                ),
                StatCard(
                  label: '记录数量',
                  value: '${records.length}',
                  icon: Icons.list_alt,
                  color: HayPetColors.primary,
                ),
                StatCard(
                  label: '平均体重',
                  value: records.isEmpty
                      ? '--'
                      : formatWeight(weightState.average, weightState.unit),
                  icon: Icons.insights,
                  color: HayPetColors.warning,
                ),
                StatCard(
                  label: '变化趋势',
                  value: records.length < 2
                      ? '--'
                      : '${change >= 0 ? '+' : ''}${formatWeight(change.abs(), weightState.unit)}',
                  icon: change >= 0
                      ? Icons.trending_up
                      : Icons.trending_down,
                  color: change >= 0 ? HayPetColors.warning : HayPetColors.info,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _SectionHeader(
          title: '最近记录',
          actionLabel: '查看全部',
          onAction: () {},
        ),
        const SizedBox(height: 10),
        if (records.isEmpty)
          const _EmptyRecordPanel()
        else
          ...records.take(5).map(
                (record) => _RecordTile(
                  title: formatWeight(record.weight, weightState.unit),
                  subtitle: _recordSubtitle(record.date, record.notes),
                  onTap: () {},
                ),
              ),
      ],
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.pet});

  final Pet pet;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: pet.coverUrl == null ? HayPetColors.primary : Colors.black,
        border: Border.all(color: HayPetColors.border, width: 1.5),
      ),
      child: Stack(
        children: [
          if (pet.coverUrl != null)
            Positioned.fill(
              child: Image.network(
                pet.coverUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            )
          else
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFFF8C42), Color(0xFFFFB347)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.18),
                    Colors.black.withValues(alpha: 0.45),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _PetAvatar(pet: pet, size: 64, showBorder: false),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '欢迎回来',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        pet.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _petSubtitle(pet),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PetPickerTile extends StatelessWidget {
  const _PetPickerTile({
    required this.pet,
    required this.selected,
    required this.onTap,
  });

  final Pet pet;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? HayPetColors.primaryBg : HayPetColors.bgElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? HayPetColors.primary : HayPetColors.border,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            _PetAvatar(pet: pet, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pet.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _petSubtitle(pet),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: HayPetColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: HayPetColors.primary)
            else
              const Icon(Icons.chevron_right, color: HayPetColors.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 18,
                backgroundColor: HayPetColors.primaryBg,
                child: Icon(Icons.monitor_weight, color: HayPetColors.primary, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: HayPetColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: HayPetColors.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              const Expanded(child: Divider(color: HayPetColors.border, thickness: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  title.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0,
                        color: HayPetColors.textSecondary,
                      ),
                ),
              ),
              const Expanded(child: Divider(color: HayPetColors.border, thickness: 1)),
            ],
          ),
        ),
        TextButton(
          onPressed: onAction,
          child: Text(actionLabel),
        ),
      ],
    );
  }
}

class _EmptyRecordPanel extends StatelessWidget {
  const _EmptyRecordPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: HayPetColors.bgElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HayPetColors.border, width: 1.5),
      ),
      child: const Column(
        children: [
          Icon(Icons.inbox_outlined, size: 36, color: HayPetColors.textTertiary),
          SizedBox(height: 8),
          Text(
            '暂无记录',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _EmptyPets extends StatelessWidget {
  const _EmptyPets({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.pets, size: 64, color: HayPetColors.primary),
            const SizedBox(height: 16),
            Text('还没有宠物档案', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text('先创建一个宠物，再同步体重、档案和记录。'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('添加宠物'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: HayPetColors.primary),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            '这部分正在对齐 Web 手机端',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: HayPetColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

class _PetAvatar extends StatelessWidget {
  const _PetAvatar({
    required this.pet,
    required this.size,
    this.showBorder = true,
  });

  final Pet? pet;
  final double size;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final avatar = pet?.avatarUrl;
    final border = showBorder
        ? Border.all(color: HayPetColors.primary, width: 1.5)
        : Border.all(color: Colors.transparent, width: 0);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: HayPetColors.primaryBg,
        border: border,
      ),
      clipBehavior: Clip.antiAlias,
      child: avatar != null && avatar.isNotEmpty
          ? Image.network(
              avatar,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _PetAvatarFallback(pet: pet),
            )
          : _PetAvatarFallback(pet: pet),
    );
  }
}

class _PetAvatarFallback extends StatelessWidget {
  const _PetAvatarFallback({required this.pet});

  final Pet? pet;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: HayPetColors.primaryBg,
      child: Icon(
        _petIconFor(pet?.type ?? 'parrot'),
        color: HayPetColors.primary,
        size: pet == null ? 18 : 26,
      ),
    );
  }
}

IconData _petIconFor(String type) {
  return switch (type) {
    'cat' => Icons.cruelty_free,
    'dog' => Icons.pets,
    'parrot' || 'bird' => Icons.flutter_dash,
    _ => Icons.pets,
  };
}

String _petSubtitle(Pet pet) {
  final parts = <String>[];
  if (pet.species != null && pet.species!.isNotEmpty) {
    parts.add(pet.species!);
  }
  if (pet.color != null && pet.color!.isNotEmpty) {
    parts.add(pet.color!);
  }
  if (pet.birthDate != null && pet.birthDate!.isNotEmpty) {
    parts.add(_ageText(pet.birthDate!));
  }
  return parts.isEmpty ? '宠物档案' : parts.join(' · ');
}

String _ageText(String dateText) {
  final date = DateTime.tryParse(dateText);
  if (date == null) return dateText;
  final now = DateTime.now();
  final monthDelta = (now.year - date.year) * 12 + now.month - date.month;
  if (monthDelta >= 12) {
    final years = monthDelta ~/ 12;
    final months = monthDelta % 12;
    return months > 0 ? '$years年$months个月' : '$years年';
  }
  if (monthDelta > 0) return '$monthDelta个月';
  return '${now.difference(date).inDays}天';
}

String _recordSubtitle(String dateText, String? notes) {
  final parts = <String>[];
  final parsed = DateTime.tryParse(dateText);
  parts.add(parsed == null
      ? dateText
      : '${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}');
  if (notes != null && notes.trim().isNotEmpty) {
    parts.add(notes.trim());
  }
  return parts.join(' · ');
}
