import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pet.dart';
import '../../providers/pet_providers.dart';
import '../../theme/theme.dart';

class PetProfileScreen extends ConsumerWidget {
  const PetProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(petStateProvider);
    final activePet = state.activePet;

    if (state.loading && state.pets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (activePet == null) {
      return _EmptyPets(
        onCreate: () => _showPetForm(context, ref),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _PetSwitcher(
          pets: state.pets,
          activePetId: activePet.id,
          onSelected: (id) =>
              ref.read(petStateProvider.notifier).setActivePet(id),
          onCreate: () => _showPetForm(context, ref),
        ),
        const SizedBox(height: 16),
        _ProfileHero(
          pet: activePet,
          onEdit: () => _showPetForm(context, ref, pet: activePet),
        ),
        const SizedBox(height: 16),
        _StatsRow(pet: activePet),
        const SizedBox(height: 16),
        _InfoSection(pet: activePet),
      ],
    );
  }

  void _showPetForm(BuildContext context, WidgetRef ref, {Pet? pet}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _PetFormSheet(pet: pet),
    );
  }
}

class _PetSwitcher extends StatelessWidget {
  const _PetSwitcher({
    required this.pets,
    required this.activePetId,
    required this.onSelected,
    required this.onCreate,
  });

  final List<Pet> pets;
  final String activePetId;
  final ValueChanged<String> onSelected;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: pets.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == pets.length) {
            return ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('添加'),
              onPressed: onCreate,
            );
          }
          final pet = pets[index];
          final selected = pet.id == activePetId;
          return ChoiceChip(
            selected: selected,
            label: Text(pet.name),
            avatar: CircleAvatar(
              backgroundColor:
                  selected ? HayPetColors.primary : HayPetColors.primaryBg,
              child: Icon(
                _iconForPet(pet.type),
                color: selected ? Colors.white : HayPetColors.primary,
                size: 18,
              ),
            ),
            onSelected: (_) => onSelected(pet.id),
          );
        },
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.pet, required this.onEdit});

  final Pet pet;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: HayPetColors.primaryBg,
              child: Icon(_iconForPet(pet.type),
                  color: HayPetColors.primary, size: 34),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pet.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _descriptionForPet(pet),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: HayPetColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '编辑档案',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.pet});

  final Pet pet;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
            child: _StatCard(
                label: '年龄',
                value: _ageLabel(pet.birthDate),
                icon: Icons.cake_outlined)),
        const SizedBox(width: 10),
        Expanded(
            child: _StatCard(
                label: '陪伴',
                value: _ageLabel(pet.contractDate),
                icon: Icons.favorite_border)),
        const SizedBox(width: 10),
        Expanded(
            child: _StatCard(
                label: '性别',
                value: _genderLabel(pet.gender),
                icon: Icons.pets)),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: HayPetColors.primary, size: 20),
            const SizedBox(height: 8),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.pet});

  final Pet pet;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('类型', _typeLabel(pet.type)),
      ('品种', _displayValue(pet.species)),
      ('颜色', _displayValue(pet.color)),
      ('生日', _displayValue(pet.birthDate)),
      ('开始饲养', _displayValue(pet.contractDate)),
      ('脚环号', _displayValue(pet.bandNumber)),
      ('出生地', _displayValue(pet.birthplace)),
      ('繁育人', _displayValue(pet.breeder)),
      ('备注', _displayValue(pet.notes)),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('基础档案', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            for (final item in items) _InfoRow(label: item.$1, value: item.$2),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 76,
            child: Text(label,
                style: const TextStyle(color: HayPetColors.textSecondary)),
          ),
          Expanded(child: Text(value)),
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
            const SizedBox(height: 12),
            ElevatedButton.icon(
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

class _PetFormSheet extends ConsumerStatefulWidget {
  const _PetFormSheet({this.pet});

  final Pet? pet;

  @override
  ConsumerState<_PetFormSheet> createState() => _PetFormSheetState();
}

class _PetFormSheetState extends ConsumerState<_PetFormSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _speciesController;
  late final TextEditingController _colorController;
  late final TextEditingController _birthDateController;
  late final TextEditingController _contractDateController;
  late final TextEditingController _notesController;
  late String _type;
  late String _gender;

  @override
  void initState() {
    super.initState();
    final pet = widget.pet;
    _nameController = TextEditingController(text: pet?.name ?? '');
    _speciesController = TextEditingController(text: pet?.species ?? '');
    _colorController = TextEditingController(text: pet?.color ?? '');
    _birthDateController = TextEditingController(text: pet?.birthDate ?? '');
    _contractDateController =
        TextEditingController(text: pet?.contractDate ?? '');
    _notesController = TextEditingController(text: pet?.notes ?? '');
    _type = pet?.type ?? 'parrot';
    _gender = pet?.gender ?? 'unknown';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _speciesController.dispose();
    _colorController.dispose();
    _birthDateController.dispose();
    _contractDateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.pet == null ? '添加宠物' : '编辑档案',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: '名字')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: '类型'),
              items: const [
                DropdownMenuItem(value: 'parrot', child: Text('鹦鹉')),
                DropdownMenuItem(value: 'cat', child: Text('猫')),
                DropdownMenuItem(value: 'dog', child: Text('狗')),
                DropdownMenuItem(value: 'other', child: Text('其他')),
              ],
              onChanged: (value) => setState(() => _type = value ?? 'parrot'),
            ),
            const SizedBox(height: 12),
            TextField(
                controller: _speciesController,
                decoration: const InputDecoration(labelText: '品种')),
            const SizedBox(height: 12),
            TextField(
                controller: _colorController,
                decoration: const InputDecoration(labelText: '颜色')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _gender,
              decoration: const InputDecoration(labelText: '性别'),
              items: const [
                DropdownMenuItem(value: 'unknown', child: Text('未知')),
                DropdownMenuItem(value: 'male', child: Text('男孩')),
                DropdownMenuItem(value: 'female', child: Text('女孩')),
              ],
              onChanged: (value) =>
                  setState(() => _gender = value ?? 'unknown'),
            ),
            const SizedBox(height: 12),
            TextField(
                controller: _birthDateController,
                decoration: const InputDecoration(labelText: '生日 YYYY-MM-DD')),
            const SizedBox(height: 12),
            TextField(
                controller: _contractDateController,
                decoration:
                    const InputDecoration(labelText: '开始饲养 YYYY-MM-DD')),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: '备注'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _submit,
                    child: const Text('保存'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final draft = PetDraft(
      name: name,
      type: _type,
      species: _emptyToNull(_speciesController.text),
      color: _emptyToNull(_colorController.text),
      gender: _gender,
      birthDate: _emptyToNull(_birthDateController.text),
      contractDate: _emptyToNull(_contractDateController.text),
      notes: _emptyToNull(_notesController.text),
    );

    final notifier = ref.read(petStateProvider.notifier);
    if (widget.pet == null) {
      await notifier.addPet(draft);
    } else {
      await notifier.updatePet(widget.pet!.id, draft);
    }
    if (mounted) Navigator.of(context).pop();
  }
}

IconData _iconForPet(String type) {
  return switch (type) {
    'cat' => Icons.cruelty_free,
    'dog' => Icons.pets,
    'parrot' || 'bird' => Icons.flutter_dash,
    _ => Icons.pets,
  };
}

String _descriptionForPet(Pet pet) {
  final parts = [_typeLabel(pet.type), pet.species, pet.color]
      .whereType<String>()
      .where((part) => part.isNotEmpty);
  return parts.join(' · ');
}

String _typeLabel(String type) {
  return switch (type) {
    'parrot' => '鹦鹉',
    'cat' => '猫',
    'dog' => '狗',
    'bird' => '鸟',
    _ => '其他',
  };
}

String _genderLabel(String gender) {
  return switch (gender) {
    'male' => '男孩',
    'female' => '女孩',
    _ => '未知',
  };
}

String _displayValue(String? value) {
  if (value == null || value.trim().isEmpty) return '未填写';
  return value;
}

String? _emptyToNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _ageLabel(String? dateText) {
  if (dateText == null || dateText.isEmpty) return '未知';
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
  final days = now.difference(date).inDays;
  return days > 0 ? '$days天' : '今天';
}
