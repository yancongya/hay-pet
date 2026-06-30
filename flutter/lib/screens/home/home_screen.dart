import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pet.dart';
import '../../models/weight_record.dart';
import '../../providers/pet_providers.dart';
import '../../providers/weight_providers.dart';
import '../../theme/theme.dart';
import '../../utils/weight_units.dart';
import '../details_screen.dart';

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

  void _showComingSoon(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> _openPetPicker() async {
    final state = ref.read(petStateProvider);
    final pets = state.pets;
    if (pets.isEmpty) {
      _showComingSoon('先添加宠物，再切换档案');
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
                },
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                _showComingSoon('宠物创建入口待接入');
              },
              icon: const Icon(Icons.add),
              label: const Text('添加宠物'),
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

    final unit = ref.read(weightStateProvider).unit;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _QuickWeightSheet(
        petName: pet.name,
        initialUnit: unit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(petStateProvider);
    final activePet = state.activePet;

    final pages = <Widget>[
      _DashboardPage(
        pet: activePet,
        onCreatePet: () => _showComingSoon('宠物创建入口待接入'),
        onViewDetails: () => _setIndex(1),
        onAddRecord: _openWeightComposer,
      ),
      DetailsScreen(onAddWeight: _openWeightComposer),
      const _PlaceholderPage(
        title: '洞察',
        icon: Icons.insights_outlined,
        description: '统计分析页还在补齐中。',
      ),
      const _PlaceholderPage(
        title: '相册',
        icon: Icons.photo_library_outlined,
        description: '照片与视频页还在补齐中。',
      ),
    ];

    return Scaffold(
      extendBody: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: SafeArea(
          bottom: false,
          child: _ShellHeader(
            pet: activePet,
            onPetTap: _openPetPicker,
            onReportTap: () => _showComingSoon('年报入口待接入'),
            onAiTap: () => _showComingSoon('AI 入口待接入'),
            onSettingsTap: () => _showComingSoon('设置页待接入'),
          ),
        ),
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openWeightComposer,
        backgroundColor: HayPetColors.primary,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _setIndex,
        backgroundColor: HayPetColors.bgElevated,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: '首页',
          ),
          NavigationDestination(
            icon: Icon(Icons.article_outlined),
            selectedIcon: Icon(Icons.article),
            label: '档案',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: '洞察',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: '相册',
          ),
        ],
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
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onPetTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: HayPetColors.primaryBg,
                shape: BoxShape.circle,
                border: Border.all(color: HayPetColors.primary, width: 1.5),
              ),
              child: _PetAvatar(pet: pet),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: onPetTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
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
          ),
          const SizedBox(width: 8),
          _HeaderIconButton(
            icon: Icons.bolt_outlined,
            onPressed: onAiTap,
          ),
          const SizedBox(width: 8),
          _HeaderIconButton(
            icon: Icons.settings_outlined,
            onPressed: onSettingsTap,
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
  });

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        backgroundColor: HayPetColors.primaryBg,
        foregroundColor: HayPetColors.text,
        minimumSize: const Size(40, 40),
      ),
    );
  }
}

class _DashboardPage extends ConsumerWidget {
  const _DashboardPage({
    required this.pet,
    required this.onCreatePet,
    required this.onViewDetails,
    required this.onAddRecord,
  });

  final Pet? pet;
  final VoidCallback onCreatePet;
  final VoidCallback onViewDetails;
  final VoidCallback onAddRecord;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weightState = ref.watch(weightStateProvider);
    final records = weightState.filteredRecords;
    final latest = weightState.latestWeight;
    final change = weightState.change;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        _HeroCard(
          pet: pet,
          onCreatePet: onCreatePet,
          onAddRecord: onAddRecord,
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width >= 600 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _StatCard(
              label: '最新体重',
              value: latest == null ? '--' : formatWeight(latest, weightState.unit),
              icon: Icons.monitor_weight,
              color: HayPetColors.success,
            ),
            _StatCard(
              label: '记录数量',
              value: '${records.length}',
              icon: Icons.list_alt,
              color: HayPetColors.primary,
            ),
            _StatCard(
              label: '平均体重',
              value: records.isEmpty ? '--' : formatWeight(weightState.average, weightState.unit),
              icon: Icons.insights,
              color: HayPetColors.warning,
            ),
            _StatCard(
              label: '变化趋势',
              value: records.length < 2
                  ? '--'
                  : '${change >= 0 ? '+' : ''}${formatWeight(change.abs(), weightState.unit)}',
              icon: change >= 0 ? Icons.trending_up : Icons.trending_down,
              color: change >= 0 ? HayPetColors.warning : HayPetColors.info,
            ),
          ],
        ),
        const SizedBox(height: 20),
        _SectionTitle(
          title: '最近记录',
          actionLabel: '查看详情',
          onAction: onViewDetails,
        ),
        const SizedBox(height: 10),
        if (records.isEmpty)
          const _EmptyStatePanel()
        else
          for (final record in records.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RecordTile(
                title: formatWeight(record.weight, weightState.unit),
                subtitle: _recordSubtitle(record.date, record.notes),
                onTap: onViewDetails,
              ),
            ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.pet,
    required this.onCreatePet,
    required this.onAddRecord,
  });

  final Pet? pet;
  final VoidCallback onCreatePet;
  final VoidCallback onAddRecord;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HayPetColors.primaryBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HayPetColors.border, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _PetAvatar(pet: pet, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pet?.name ?? '还没有选择宠物',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pet == null ? '先添加宠物，再开始记录' : _petSubtitle(pet!),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: HayPetColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onAddRecord,
                  icon: const Icon(Icons.add),
                  label: const Text('记录'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCreatePet,
                  icon: const Icon(Icons.pets_outlined),
                  label: const Text('宠物'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HayPetColors.bgElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HayPetColors.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: HayPetColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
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
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: HayPetColors.bgElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HayPetColors.border, width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: HayPetColors.primaryBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.monitor_weight, color: HayPetColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: HayPetColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: HayPetColors.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _EmptyStatePanel extends StatelessWidget {
  const _EmptyStatePanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: HayPetColors.bgElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HayPetColors.border, width: 1.2),
      ),
      child: const Text(
        '还没有记录，点击中间的记录按钮开始添加。',
        style: TextStyle(color: HayPetColors.textSecondary),
      ),
    );
  }
}

class _PetAvatar extends StatelessWidget {
  const _PetAvatar({required this.pet, this.size = 40});

  final Pet? pet;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircleAvatar(
        backgroundColor: HayPetColors.primaryBg,
        foregroundImage: pet?.avatarUrl != null ? NetworkImage(pet!.avatarUrl!) : null,
        child: pet == null
            ? const Icon(Icons.pets, color: HayPetColors.primary)
            : Text(
                pet!.name.isNotEmpty ? pet!.name[0] : '?',
                style: const TextStyle(
                  color: HayPetColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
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
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? HayPetColors.primaryBg : HayPetColors.bgElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? HayPetColors.primary : HayPetColors.border,
            width: 1.2,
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
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _petSubtitle(pet),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: HayPetColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: HayPetColors.primary)
            else
              const Icon(Icons.radio_button_unchecked, color: HayPetColors.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({
    required this.title,
    required this.icon,
    required this.description,
  });

  final String title;
  final IconData icon;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: HayPetColors.primary),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: HayPetColors.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickWeightSheet extends ConsumerStatefulWidget {
  const _QuickWeightSheet({
    required this.petName,
    required this.initialUnit,
  });

  final String petName;
  final WeightUnit initialUnit;

  @override
  ConsumerState<_QuickWeightSheet> createState() => _QuickWeightSheetState();
}

class _QuickWeightSheetState extends ConsumerState<_QuickWeightSheet> {
  late final TextEditingController _weightController;
  late final TextEditingController _notesController;
  late WeightUnit _unit;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController();
    _notesController = TextEditingController();
    _unit = widget.initialUnit;
    _date = DateTime.now();
  }

  @override
  void dispose() {
    _weightController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _submit() async {
    final rawWeight = double.tryParse(_weightController.text.trim());
    if (rawWeight == null || rawWeight <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入有效体重')),
      );
      return;
    }

    final notes = _notesController.text.trim();
    final grams = weightToGrams(rawWeight, _unit.label);
    await ref.read(weightStateProvider.notifier).addWeight(
          WeightDraft(
            weight: grams,
            unit: 'g',
            date: _date.toIso8601String().split('T').first,
            notes: notes.isEmpty ? null : notes,
          ),
        );

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('记录已保存')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '为 ${widget.petName} 记录体重',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: '体重',
                  hintText: '输入数值',
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<WeightUnit>(
                segments: const [
                  ButtonSegment(value: WeightUnit.gram, label: Text('g')),
                  ButtonSegment(value: WeightUnit.kilogram, label: Text('kg')),
                  ButtonSegment(value: WeightUnit.pound, label: Text('lb')),
                ],
                selected: {_unit},
                onSelectionChanged: (selected) {
                  setState(() => _unit = selected.first);
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(_date.toIso8601String().split('T').first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '备注',
                  hintText: '可选',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _submit,
                child: const Text('保存记录'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _petSubtitle(Pet pet) {
  final parts = <String>[];
  if (pet.species != null && pet.species!.trim().isNotEmpty) {
    parts.add(pet.species!.trim());
  }
  final age = _ageText(pet.birthDate);
  if (age != null) {
    parts.add(age);
  }
  return parts.isEmpty ? '档案待补充' : parts.join(' · ');
}

String? _ageText(String? dateText) {
  if (dateText == null || dateText.isEmpty) return null;
  final date = DateTime.tryParse(dateText);
  if (date == null) return dateText;

  final now = DateTime.now();
  var years = now.year - date.year;
  var months = now.month - date.month;
  if (now.day < date.day) {
    months -= 1;
  }
  if (months < 0) {
    years -= 1;
    months += 12;
  }

  if (years <= 0 && months <= 0) {
    return '不足1个月';
  }
  if (years <= 0) {
    return '$months 个月';
  }
  if (months <= 0) {
    return '$years 岁';
  }
  return '$years 岁 $months 个月';
}

String _recordSubtitle(String dateText, String? notes) {
  final date = DateTime.tryParse(dateText);
  final dateLabel = date == null
      ? dateText
      : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  if (notes != null && notes.trim().isNotEmpty) {
    return '$dateLabel · ${notes.trim()}';
  }
  return dateLabel;
}
