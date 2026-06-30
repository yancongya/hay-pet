import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/pet.dart';
import '../providers/pet_providers.dart';
import '../providers/weight_providers.dart';
import '../theme/theme.dart';
import '../utils/weight_units.dart';
import '../widgets/recent_record_tile.dart';
import '../widgets/stat_card.dart';
import 'pet_profile/pet_profile_screen.dart';

class DetailsScreen extends ConsumerWidget {
  const DetailsScreen({
    super.key,
    required this.onAddWeight,
  });

  final VoidCallback onAddWeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final petState = ref.watch(petStateProvider);
    final weightState = ref.watch(weightStateProvider);
    final pet = petState.activePet;

    if (petState.loading && petState.pets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (pet == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.pets_outlined, size: 48, color: HayPetColors.primary),
              const SizedBox(height: 12),
              Text(
                '先选择一个宠物，再查看详情。',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: onAddWeight,
                child: const Text('去记录'),
              ),
            ],
          ),
        ),
      );
    }

    final records = weightState.filteredRecords;
    final latest = weightState.latestWeight;
    final change = weightState.change;

    return RefreshIndicator(
      onRefresh: () => ref.read(weightStateProvider.notifier).loadWeights(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          _ProfileCard(
            pet: pet,
            onEdit: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PetProfileScreen(),
                ),
              );
            },
          ),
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
                    value: latest == null
                        ? '--'
                        : formatWeight(latest, weightState.unit),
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
            actionLabel: '新增记录',
            onAction: onAddWeight,
          ),
          const SizedBox(height: 10),
          if (records.isEmpty)
            const _EmptyPanel(message: '还没有体重记录。')
          else
            ...records.map(
              (record) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: RecentRecordTile(
                  title: formatWeight(record.weight, weightState.unit),
                  subtitle: _subtitle(record.date, record.notes),
                  icon: Icons.monitor_weight_outlined,
                  trailing: record.unit,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.pet,
    required this.onEdit,
  });

  final Pet pet;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: HayPetColors.bgElevated,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: HayPetColors.border, width: 1.5),
      ),
      child: Row(
        children: [
          _PetAvatar(pet: pet, size: 68),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pet.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  _profileSubtitle(pet),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: HayPetColors.textSecondary,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.tonal(
            onPressed: onEdit,
            child: const Text('编辑档案'),
          ),
        ],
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
        Expanded(child: Container(height: 1, color: HayPetColors.border)),
        const SizedBox(width: 10),
        Text(
          title.toUpperCase(),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                letterSpacing: 0,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Container(height: 1, color: HayPetColors.border)),
        const SizedBox(width: 10),
        TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: HayPetColors.bgElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HayPetColors.border, width: 1.5),
      ),
      child: Text(
        message,
        style: const TextStyle(color: HayPetColors.textSecondary),
      ),
    );
  }
}

class _PetAvatar extends StatelessWidget {
  const _PetAvatar({
    required this.pet,
    required this.size,
  });

  final Pet pet;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: pet.avatarUrl == null
            ? Container(
                color: HayPetColors.primaryBg,
                child: Icon(
                  _iconForPet(pet.type),
                  size: size * 0.5,
                  color: HayPetColors.primary,
                ),
              )
            : Image.network(
                pet.avatarUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: HayPetColors.primaryBg,
                  child: Icon(
                    _iconForPet(pet.type),
                    size: size * 0.5,
                    color: HayPetColors.primary,
                  ),
                ),
              ),
      ),
    );
  }
}

String _subtitle(String dateText, String? notes) {
  final date = DateTime.tryParse(dateText);
  final dateLabel = date == null
      ? dateText
      : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  if (notes != null && notes.trim().isNotEmpty) {
    return '$dateLabel · ${notes.trim()}';
  }
  return dateLabel;
}

String _profileSubtitle(Pet pet) {
  final parts = <String>[];
  if (pet.species != null && pet.species!.trim().isNotEmpty) {
    parts.add(pet.species!.trim());
  }
  if (pet.gender.trim().isNotEmpty) {
    parts.add(pet.gender.trim());
  }
  if (pet.birthDate != null && pet.birthDate!.trim().isNotEmpty) {
    parts.add(pet.birthDate!.trim());
  }
  return parts.isEmpty ? '档案待完善' : parts.join(' · ');
}

IconData _iconForPet(String? type) {
  switch (type) {
    case 'bird':
      return Icons.flutter_dash;
    case 'cat':
      return Icons.pets;
    case 'dog':
      return Icons.fmd_good_outlined;
    case 'fish':
      return Icons.water_drop_outlined;
    case 'rabbit':
      return Icons.egg_alt_outlined;
    default:
      return Icons.pets_outlined;
  }
}
