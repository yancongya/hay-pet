import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../l10n/app_localizations.dart';
import '../../models/event_record.dart';
import '../../models/pet.dart';
import '../../models/pet_config.dart';
import '../../providers/event_providers.dart';
import '../../providers/pet_config_provider.dart';
import '../../providers/pet_providers.dart';
import '../../providers/settings_providers.dart';
import '../../theme/tokens.dart';
import '../../utils/pet_utils.dart';
import '../../utils/user_facing_error.dart';
import '../../widgets/common/media_image.dart';
import '../../widgets/common/pet_avatar.dart';

class PetProfileScreen extends ConsumerWidget {
  const PetProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(petStateProvider);
    final activePet = state.activePet;

    if (state.loading && state.pets.isEmpty) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (activePet == null) {
      return Scaffold(
        backgroundColor: HayPetSurface.scaffold(context),
        appBar: AppBar(title: const Text('宠物档案')),
        body: _EmptyPets(
          onCreate: () => _showPetForm(context, ref),
        ),
      );
    }

    return Scaffold(
      backgroundColor: HayPetSurface.scaffold(context),
      appBar: AppBar(title: const Text('宠物档案')),
      body: ListView(
        key: ValueKey(activePet.id),
        padding: const EdgeInsets.fromLTRB(
            HayPetSpacing.lg, HayPetSpacing.lg, HayPetSpacing.lg, 24),
        children: [
          _PetSwitcher(
            pets: state.pets,
            activePetId: activePet.id,
            onSelected: (id) =>
                ref.read(petStateProvider.notifier).setActivePet(id),
            onCreate: () => _showPetForm(context, ref),
          ),
          const SizedBox(height: HayPetSpacing.lg),
          _ProfileHero(pet: activePet),
          const SizedBox(height: HayPetSpacing.lg),
          _StatsRow(pet: activePet),
          const SizedBox(height: HayPetSpacing.lg),
          _BasicInfoSection(pet: activePet),
          const SizedBox(height: HayPetSpacing.lg),
          _TagsSection(pet: activePet),
          const SizedBox(height: HayPetSpacing.lg),
          _HealthSection(pet: activePet),
        ],
      ),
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

// ============ Pet Switcher ============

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
      height:
          (MediaQuery.textScalerOf(context).scale(14) + 34).clamp(48.0, 100.0),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: pets.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: HayPetSpacing.sm),
        itemBuilder: (context, index) {
          if (index == pets.length) {
            return ActionChip(
              avatar: Icon(
                Icons.add,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              label: const Text('添加'),
              labelStyle: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              onPressed: onCreate,
            );
          }
          final pet = pets[index];
          final selected = pet.id == activePetId;
          return ChoiceChip(
            selected: selected,
            label: Text(pet.name),
            labelStyle: TextStyle(
              color: selected
                  ? Theme.of(context).colorScheme.onPrimary
                  : HayPetText.primary(context),
              fontWeight: FontWeight.w700,
            ),
            backgroundColor: HayPetSurface.elevated(context),
            selectedColor: Theme.of(context).colorScheme.primary,
            avatar: PetAvatar(pet: pet, size: 28),
            onSelected: (_) => onSelected(pet.id),
          );
        },
      ),
    );
  }
}

// ============ Profile Hero ============

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.pet});
  final Pet pet;

  @override
  Widget build(BuildContext context) {
    final coverUrl = _mediaUrl(pet.coverUrl) ?? _mediaUrl(pet.avatarUrl);
    return Consumer(
      builder: (context, ref, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(HayPetRadius.lg),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: coverUrl == null
                    ? ColoredBox(color: HayPetSurface.card(context))
                    : MediaImage(
                        coverUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => DecoratedBox(
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.inverseSurface,
                          ),
                        ),
                      ),
              ),
              if (coverUrl != null)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.10),
                          Colors.black.withValues(alpha: 0.54),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: HayPetSpacing.sm,
                right: HayPetSpacing.sm,
                child: _HeroMediaButton(
                  icon: Icons.image_outlined,
                  label: '设置封面',
                  onTap: () => _showPetMediaSheet(
                    context,
                    ref,
                    pet,
                    target: _PetMediaTarget.cover,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 48, 20, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: coverUrl != null
                                ? Colors.white.withValues(alpha: 0.92)
                                : HayPetSurface.cardSecondary(context),
                          ),
                          child: PetAvatar(pet: pet, size: 94),
                        ),
                        Positioned(
                          right: -4,
                          bottom: -4,
                          child: _RoundMediaButton(
                            icon: Icons.photo_camera_outlined,
                            onTap: () => _showPetMediaSheet(
                              context,
                              ref,
                              pet,
                              target: _PetMediaTarget.avatar,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: HayPetSpacing.md),
                    Text(
                      pet.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: coverUrl != null
                            ? Colors.white
                            : HayPetText.primary(context),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        shadows: coverUrl != null
                            ? const [
                                Shadow(
                                  color: Colors.black45,
                                  offset: Offset(0, 1),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _descriptionForPet(
                        pet,
                        ref.watch(petConfigProvider).config,
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: coverUrl != null
                            ? Colors.white.withValues(alpha: 0.86)
                            : HayPetText.secondary(context),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        shadows: coverUrl != null
                            ? const [
                                Shadow(
                                  color: Colors.black38,
                                  offset: Offset(0, 1),
                                  blurRadius: 6,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroMediaButton extends StatelessWidget {
  const _HeroMediaButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.36),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundMediaButton extends StatelessWidget {
  const _RoundMediaButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.primary,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    );
  }
}

enum _PetMediaTarget { avatar, cover }

extension on _PetMediaTarget {
  String get label => this == _PetMediaTarget.avatar ? '头像' : '封面';
  String get field => this == _PetMediaTarget.avatar ? 'avatarUrl' : 'coverUrl';
}

void _showPetMediaSheet(
  BuildContext context,
  WidgetRef ref,
  Pet pet, {
  required _PetMediaTarget target,
}) {
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: HayPetSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text('从相册选择${target.label}'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await _pickPetMedia(context, ref, pet, target);
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined),
                title: const Text('从默认头像选择'),
                enabled: target == _PetMediaTarget.avatar,
                onTap: target == _PetMediaTarget.avatar
                    ? () {
                        Navigator.of(sheetContext).pop();
                        _showDefaultAvatarSheet(context, ref, pet);
                      }
                    : null,
              ),
              ListTile(
                leading: const Icon(Icons.link_outlined),
                title: Text('输入${target.label} URL'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _showPetMediaUrlDialog(context, ref, pet, target);
                },
              ),
              if ((_targetMediaValue(pet, target) ?? '').trim().isNotEmpty)
                ListTile(
                  leading: Icon(
                    Icons.delete_outline,
                    color: HayPetSemantic.error(context),
                  ),
                  title: Text('清除${target.label}'),
                  textColor: HayPetSemantic.error(context),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _savePetMedia(context, ref, pet, target, '');
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

void _showDefaultAvatarSheet(
  BuildContext context,
  WidgetRef ref,
  Pet pet,
) {
  final presets = ref.read(petConfigProvider).config.avatarPresets;
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '选择默认头像',
                style: HayPetTextStyles.title(context),
              ),
              const SizedBox(height: HayPetSpacing.md),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.86,
                  ),
                  itemCount: presets.length,
                  itemBuilder: (context, index) {
                    final preset = presets[index];
                    return _DefaultAvatarTile(
                      name: preset.name,
                      asset: preset.asset,
                      selected: pet.avatarUrl == preset.asset,
                      onTap: () async {
                        Navigator.of(sheetContext).pop();
                        await _savePetMedia(
                          context,
                          ref,
                          pet,
                          _PetMediaTarget.avatar,
                          preset.asset,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _DefaultAvatarTile extends StatelessWidget {
  const _DefaultAvatarTile({
    required this.name,
    required this.asset,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String asset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(HayPetRadius.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).colorScheme.primaryContainer
              : HayPetSurface.elevated(context),
          borderRadius: BorderRadius.circular(HayPetRadius.md),
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PetAvatar.image(imageUrl: asset, size: 54),
              const SizedBox(height: 8),
              Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: HayPetText.primary(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _pickPetMedia(
  BuildContext context,
  WidgetRef ref,
  Pet pet,
  _PetMediaTarget target,
) async {
  final notifier = ref.read(petStateProvider.notifier);
  bool isCurrent() =>
      context.mounted &&
      identical(ref.read(petStateProvider.notifier), notifier) &&
      ref.read(petStateProvider).activePet?.id == pet.id;
  try {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: target == _PetMediaTarget.cover ? 88 : 86,
      maxWidth: target == _PetMediaTarget.cover ? 1600 : 800,
    );
    if (file == null || !isCurrent()) return;
    final bytes = await file.readAsBytes();
    if (!isCurrent()) return;
    final media = ref.read(settingsProvider).media;
    final maxSize = target == _PetMediaTarget.cover
        ? media.maxCoverSize
        : media.maxAvatarSize;
    if (bytes.length > maxSize * 1024 * 1024) {
      throw Exception('${target.label}不能超过 $maxSize MB');
    }
    final mime = file.mimeType ?? 'image/jpeg';
    final dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
    if (!context.mounted || !isCurrent()) return;
    await _savePetMedia(context, ref, pet, target, dataUrl);
  } catch (error) {
    if (!context.mounted || !isCurrent()) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(userFacingError(error, fallback: '图片保存失败，请重试'))),
    );
  }
}

void _showPetMediaUrlDialog(
  BuildContext context,
  WidgetRef ref,
  Pet pet,
  _PetMediaTarget target,
) {
  final controller =
      TextEditingController(text: _targetMediaValue(pet, target));
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text('设置${target.label} URL'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'https://...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final value = controller.text.trim();
              Navigator.of(dialogContext).pop();
              await _savePetMedia(context, ref, pet, target, value);
            },
            child: const Text('保存'),
          ),
        ],
      );
    },
  );
}

Future<void> _savePetMedia(
  BuildContext context,
  WidgetRef ref,
  Pet pet,
  _PetMediaTarget target,
  String value,
) async {
  final oldValue = _targetMediaValue(pet, target);
  final saved = await _savePetUpdate(
    context,
    ref,
    pet,
    PetDraft(
      name: pet.name,
      type: pet.type,
      species: pet.species,
      color: pet.color,
      gender: pet.gender,
      birthDate: pet.birthDate,
      contractDate: pet.contractDate,
      bandNumber: pet.bandNumber,
      birthplace: pet.birthplace,
      breeder: pet.breeder,
      avatarUrl: target == _PetMediaTarget.avatar ? value : pet.avatarUrl,
      coverUrl: target == _PetMediaTarget.cover ? value : pet.coverUrl,
      notes: pet.notes,
      personalityTags: pet.personalityTags,
      habitTags: pet.habitTags,
      neutered: pet.neutered,
      allergies: pet.allergies,
      medicalHistory: pet.medicalHistory,
    ),
  );
  if (!saved) return;
  await _logProfileChange(
    ref,
    field: target.field,
    oldValue: oldValue,
    newValue: value,
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('${target.label}已保存'),
      duration: const Duration(seconds: 1),
    ),
  );
}

String? _targetMediaValue(Pet pet, _PetMediaTarget target) {
  return target == _PetMediaTarget.avatar ? pet.avatarUrl : pet.coverUrl;
}

String? _mediaUrl(String? value) {
  final url = value?.trim();
  return url == null || url.isEmpty ? null : url;
}

// ============ Stats Row ============

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.pet});
  final Pet pet;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: _MiniStat(
            label: l10n.age,
            value: ageText(pet.birthDate) ?? '未知',
            icon: Icons.cake_outlined,
            color: HayPetSemantic.warning(context),
          ),
        ),
        const SizedBox(width: HayPetSpacing.sm),
        Expanded(
          child: _MiniStat(
            label: l10n.companionDuration,
            value: contractDurationText(pet.contractDate) ?? '未知',
            icon: Icons.favorite_border,
            color: const Color(0xFFEC4899),
          ),
        ),
        const SizedBox(width: HayPetSpacing.sm),
        Expanded(
          child: _MiniStat(
            label: l10n.profileGender,
            value: _genderLabel(pet.gender),
            icon: Icons.star_outline,
            color: HayPetSemantic.info(context),
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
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
      padding: const EdgeInsets.all(HayPetSpacing.md),
      decoration: BoxDecoration(
        color: HayPetSurface.card(context),
        borderRadius: HayPetRadius.xlAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: HayPetSpacing.sm),
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: HayPetText.secondary(context))),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                color: HayPetText.primary(context),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              )),
        ],
      ),
    );
  }
}

// ============ Basic Info Section (Inline Edit) ============

class _BasicInfoSection extends ConsumerStatefulWidget {
  const _BasicInfoSection({required this.pet});
  final Pet pet;

  @override
  ConsumerState<_BasicInfoSection> createState() => _BasicInfoSectionState();
}

class _BasicInfoSectionState extends ConsumerState<_BasicInfoSection> {
  String? _editingField;
  dynamic _editValue;
  bool _saving = false;

  void _startEdit(String field, dynamic currentValue) {
    if (_saving) return;
    setState(() {
      _editingField = field;
      _editValue = currentValue ?? '';
    });
  }

  void _cancelEdit() {
    if (_saving) return;
    setState(() {
      _editingField = null;
      _editValue = null;
    });
  }

  Future<void> _saveField(String field) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final pet = widget.pet;
      final val = _editValue;
      final oldVal = _profileFieldValue(pet, field);
      if ((field == 'type' || field == 'species' || field == 'color') &&
          (oldVal ?? '') == (val ?? '')) {
        setState(() {
          _editingField = null;
          _editValue = null;
        });
        return;
      }
      final config = ref.read(petConfigProvider).config;
      final nextType = field == 'type' ? val?.toString() ?? pet.type : pet.type;
      final nextSpecies = field == 'type'
          ? null
          : field == 'species'
              ? val?.toString()
              : pet.species;
      final nextBreed = config.breedById(nextSpecies);
      final candidateColor = field == 'type' || field == 'species'
          ? null
          : field == 'color'
              ? val?.toString()
              : pet.color;
      final nextColor =
          field != 'type' && field != 'species' && field != 'color'
              ? pet.color
              : config
                      .colorsForBreed(nextBreed)
                      .any((item) => item.id == candidateColor)
                  ? candidateColor
                  : null;
      final saved = await _savePetUpdate(
        context,
        ref,
        pet,
        PetDraft(
          name: field == 'name' ? val : pet.name,
          type: nextType,
          species: nextSpecies,
          color: nextColor,
          gender: field == 'gender' ? val : pet.gender,
          birthDate: field == 'birthDate'
              ? _emptyToNull(val?.toString() ?? '')
              : pet.birthDate,
          contractDate: field == 'contractDate'
              ? _emptyToNull(val?.toString() ?? '')
              : pet.contractDate,
          bandNumber: field == 'bandNumber'
              ? _emptyToNull(val?.toString() ?? '')
              : pet.bandNumber,
          birthplace: field == 'birthplace'
              ? _emptyToNull(val?.toString() ?? '')
              : pet.birthplace,
          breeder: field == 'breeder'
              ? _emptyToNull(val?.toString() ?? '')
              : pet.breeder,
          avatarUrl: pet.avatarUrl,
          coverUrl: pet.coverUrl,
          notes: field == 'notes'
              ? _emptyToNull(val?.toString() ?? '')
              : pet.notes,
          personalityTags: pet.personalityTags,
          habitTags: pet.habitTags,
          neutered: pet.neutered,
          allergies: pet.allergies,
          medicalHistory: pet.medicalHistory,
        ),
      );
      if (!saved) return;
      await _logProfileChange(
        ref,
        field: field,
        oldValue: oldVal,
        newValue: val,
      );
      if (!mounted || widget.pet.id != pet.id) return;
      setState(() {
        _editingField = null;
        _editValue = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已保存'), duration: Duration(seconds: 1)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pet = widget.pet;
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(petConfigProvider).config;
    final breed = config.breedById(pet.species);
    List<String> withStoredValue(Iterable<String> values, String? stored) => [
          ...values,
          if (stored != null && stored.isNotEmpty && !values.contains(stored))
            stored,
        ];
    final typeOptions =
        withStoredValue(config.enabledTypes.map((item) => item.id), pet.type);
    final breedOptions = withStoredValue(
        config.breedsForType(pet.type).map((item) => item.id), pet.species);
    final colorOptions = withStoredValue(
        config.colorsForBreed(breed).map((item) => item.id), pet.color);

    final fields = [
      _FieldDef(
          'name', l10n.profileName, pet.name, _FieldKind.text, null, pet.name),
      _FieldDef('type', l10n.profileType, _typeLabel(pet.type, config),
          _FieldKind.dropdown, typeOptions, pet.type, config),
      _FieldDef(
          'species',
          l10n.profileSpecies,
          _breedLabel(pet.species, config),
          _FieldKind.dropdown,
          breedOptions,
          pet.species,
          config),
      _FieldDef('color', l10n.profileColor, _colorLabel(pet.color, config),
          _FieldKind.dropdown, colorOptions, pet.color, config),
      _FieldDef('gender', l10n.profileGender, _genderLabel(pet.gender),
          _FieldKind.radio, ['male', 'female', 'unknown'], pet.gender),
      _FieldDef('birthDate', l10n.profileBirthDate, pet.birthDate ?? '',
          _FieldKind.date, null, pet.birthDate),
      _FieldDef('contractDate', l10n.profileContractDate,
          pet.contractDate ?? '', _FieldKind.date, null, pet.contractDate),
      _FieldDef('bandNumber', l10n.profileBandNumber, pet.bandNumber ?? '',
          _FieldKind.text, null, pet.bandNumber),
      _FieldDef('birthplace', l10n.profileBirthplace, pet.birthplace ?? '',
          _FieldKind.text, null, pet.birthplace),
      _FieldDef('breeder', l10n.profileBreeder, pet.breeder ?? '',
          _FieldKind.text, null, pet.breeder),
      _FieldDef('notes', l10n.profileNotes, pet.notes ?? '',
          _FieldKind.textarea, null, pet.notes),
    ];

    return Card(
      key: const ValueKey('profile-basic-info-section'),
      child: Padding(
        padding: const EdgeInsets.all(HayPetSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.profileBasicInfo, style: HayPetTextStyles.title(context)),
            const SizedBox(height: HayPetSpacing.md),
            for (final field in fields)
              _InlineEditRow(
                fieldKey: field.key,
                label: field.label,
                value: field.displayValue.isEmpty
                    ? l10n.profileNotFilled
                    : field.displayValue,
                isEditing: _editingField == field.key,
                busy: _saving,
                editValue: _editValue,
                kind: field.kind,
                options: field.options,
                config: field.config,
                onStartEdit: () => _startEdit(field.key, field.rawValue),
                onSave: () => _saveField(field.key),
                onCancel: _cancelEdit,
                onChanged: (v) => setState(() => _editValue = v),
              ),
          ],
        ),
      ),
    );
  }
}

enum _FieldKind { text, textarea, dropdown, radio, date }

class _FieldDef {
  final String key;
  final String label;
  final String displayValue;
  final dynamic rawValue;
  final _FieldKind kind;
  final List<String>? options;
  final PetConfig? config;
  _FieldDef(this.key, this.label, this.displayValue, this.kind,
      [this.options, this.rawValue, this.config]);
}

class _InlineEditRow extends StatelessWidget {
  const _InlineEditRow({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.isEditing,
    required this.kind,
    required this.onStartEdit,
    required this.onSave,
    required this.onCancel,
    this.busy = false,
    this.editValue,
    this.options,
    this.config,
    this.onChanged,
  });

  final String fieldKey;
  final String label;
  final String value;
  final bool isEditing;
  final bool busy;
  final _FieldKind kind;
  final dynamic editValue;
  final List<String>? options;
  final PetConfig? config;
  final VoidCallback onStartEdit;
  final VoidCallback onSave;
  final VoidCallback onCancel;
  final ValueChanged<dynamic>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12, color: HayPetText.secondary(context))),
          const SizedBox(height: 4),
          if (isEditing) _buildEditor(context) else _buildDisplay(context),
        ],
      ),
    );
  }

  Widget _buildDisplay(BuildContext context) {
    return InkWell(
      key: ValueKey('profile-edit-$fieldKey'),
      onTap: busy ? null : onStartEdit,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  color: HayPetText.primary(context),
                  fontSize: 14,
                ),
              ),
            ),
            Icon(Icons.edit_outlined,
                size: 14, color: HayPetText.tertiary(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildEditor(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (kind == _FieldKind.text || kind == _FieldKind.textarea)
          _ProfileTextEditor(
            key: ValueKey('profile-text-$fieldKey'),
            value: editValue?.toString() ?? '',
            busy: busy,
            multiline: kind == _FieldKind.textarea,
            onChanged: onChanged,
          )
        else if (kind == _FieldKind.dropdown && options != null)
          DropdownButton<String>(
            value: options!.contains(editValue?.toString())
                ? editValue?.toString()
                : null,
            hint: const Text('请选择'),
            isExpanded: true,
            items: options!
                .map((o) => DropdownMenuItem(
                    value: o, child: Text(_optionLabel(o, config))))
                .toList(),
            onChanged: busy ? null : onChanged,
          )
        else if (kind == _FieldKind.radio && options != null)
          Wrap(
            spacing: 8,
            children: options!
                .map((o) => ChoiceChip(
                      label: Text(_genderLabel(o)),
                      selected: editValue == o,
                      onSelected: busy ? null : (_) => onChanged?.call(o),
                    ))
                .toList(),
          )
        else if (kind == _FieldKind.date)
          TextField(
            key: ValueKey('profile-date-$fieldKey'),
            enabled: !busy,
            controller:
                TextEditingController(text: editValue?.toString() ?? ''),
            readOnly: true,
            onTap: () async {
              final current = DateTime.tryParse(editValue?.toString() ?? '');
              final picked = await showDatePicker(
                context: context,
                initialDate: current ?? DateTime.now(),
                firstDate: DateTime(1990),
                lastDate: DateTime.now(),
                helpText: '选择日期',
                cancelText: '取消',
                confirmText: '确定',
              );
              if (picked != null) {
                onChanged?.call(_formatDate(picked));
              }
            },
            decoration: InputDecoration(
              hintText: 'YYYY-MM-DD',
              suffixIcon: editValue == null || editValue.toString().isEmpty
                  ? const Icon(Icons.calendar_month_outlined)
                  : IconButton(
                      key: ValueKey('profile-clear-date-$fieldKey'),
                      icon: const Icon(Icons.clear),
                      onPressed: busy ? null : () => onChanged?.call(null),
                    ),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            IconButton(
              tooltip: '保存',
              onPressed: busy ? null : onSave,
              icon: const Icon(Icons.check, size: 18),
              style: IconButton.styleFrom(
                  backgroundColor:
                      HayPetSemantic.success(context).withValues(alpha: 0.12)),
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: '取消',
              onPressed: busy ? null : onCancel,
              icon: const Icon(Icons.close, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ],
    );
  }
}

/// A persistent editor controller keeps selection/composition alive while the
/// surrounding provider draft is updated on each keystroke.
class _ProfileTextEditor extends StatefulWidget {
  const _ProfileTextEditor({
    super.key,
    required this.value,
    required this.busy,
    required this.multiline,
    required this.onChanged,
  });
  final String value;
  final bool busy;
  final bool multiline;
  final ValueChanged<dynamic>? onChanged;

  @override
  State<_ProfileTextEditor> createState() => _ProfileTextEditorState();
}

class _ProfileTextEditorState extends State<_ProfileTextEditor> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant _ProfileTextEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.value) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        enabled: !widget.busy,
        controller: _controller,
        onChanged: widget.onChanged,
        maxLines: widget.multiline ? 3 : 1,
        autofocus: true,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      );
}

// ============ Tags Section ============

class _TagsSection extends ConsumerStatefulWidget {
  const _TagsSection({required this.pet});
  final Pet pet;

  @override
  ConsumerState<_TagsSection> createState() => _TagsSectionState();
}

class _TagsSectionState extends ConsumerState<_TagsSection> {
  late List<String> _personalityTags;
  late List<String> _habitTags;
  String? _inputGroup;
  bool _saving = false;
  final _inputController = TextEditingController();

  static const _colors = [
    Color(0xFFFF8C42),
    Color(0xFF10B981),
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
  ];

  @override
  void initState() {
    super.initState();
    _personalityTags = [...widget.pet.personalityTags];
    _habitTags = [...widget.pet.habitTags];
  }

  @override
  void didUpdateWidget(covariant _TagsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pet.id != widget.pet.id ||
        oldWidget.pet.updatedAt != widget.pet.updatedAt) {
      _personalityTags = [...widget.pet.personalityTags];
      _habitTags = [...widget.pet.habitTags];
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _addTag(String group) async {
    final tag = _inputController.text.trim();
    final tags = group == 'personality' ? _personalityTags : _habitTags;
    if (_saving || tag.isEmpty || tags.contains(tag)) return;
    final personality =
        group == 'personality' ? [...tags, tag] : _personalityTags;
    final habits = group == 'habit' ? [...tags, tag] : _habitTags;
    if (!await _saveTags(personality, habits) || !mounted) return;
    setState(() {
      _inputController.clear();
      _inputGroup = null;
    });
  }

  Future<void> _removeTag(String group, int index) async {
    if (_saving) return;
    final personality = [..._personalityTags];
    final habits = [..._habitTags];
    (group == 'personality' ? personality : habits).removeAt(index);
    await _saveTags(personality, habits);
  }

  Future<bool> _saveTags(
      List<String> personalityTags, List<String> habitTags) async {
    if (_saving) return false;
    final pet = widget.pet;
    setState(() => _saving = true);
    try {
      final saved = await _savePetUpdate(
        context,
        ref,
        pet,
        PetDraft(
          name: pet.name,
          type: pet.type,
          species: pet.species,
          color: pet.color,
          gender: pet.gender,
          birthDate: pet.birthDate,
          contractDate: pet.contractDate,
          bandNumber: pet.bandNumber,
          birthplace: pet.birthplace,
          breeder: pet.breeder,
          avatarUrl: pet.avatarUrl,
          coverUrl: pet.coverUrl,
          notes: pet.notes,
          personalityTags: personalityTags,
          habitTags: habitTags,
          neutered: pet.neutered,
          allergies: pet.allergies,
          medicalHistory: pet.medicalHistory,
        ),
      );
      if (!saved || !mounted || widget.pet.id != pet.id) return false;
      setState(() {
        _personalityTags = [...personalityTags];
        _habitTags = [...habitTags];
      });
      return true;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('profile-tags-section'),
      child: Padding(
        padding: const EdgeInsets.all(HayPetSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '标签',
              style: TextStyle(
                color: HayPetText.primary(context),
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: HayPetSpacing.md),
            _buildGroup('性格标签', 'personality', _personalityTags),
            const SizedBox(height: HayPetSpacing.md),
            _buildGroup('习惯标签', 'habit', _habitTags),
          ],
        ),
      ),
    );
  }

  Widget _buildGroup(String label, String group, List<String> tags) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < tags.length; i++)
              Chip(
                label: Text(tags[i]),
                backgroundColor:
                    _colors[i % _colors.length].withValues(alpha: 0.12),
                deleteIcon: const Icon(Icons.close, size: 14),
                onDeleted: _saving ? null : () => _removeTag(group, i),
              ),
            if (_inputGroup == group)
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _inputController,
                  enabled: !_saving,
                  autofocus: true,
                  onSubmitted: (_) => _addTag(group),
                  decoration: const InputDecoration(hintText: '新标签'),
                ),
              )
            else
              ActionChip(
                label: const Text('添加'),
                onPressed: _saving
                    ? null
                    : () => setState(() {
                          _inputController.clear();
                          _inputGroup = group;
                        }),
              ),
          ],
        ),
      ],
    );
  }
}

// ============ Health Section ============

class _HealthSection extends ConsumerStatefulWidget {
  const _HealthSection({required this.pet});
  final Pet pet;

  @override
  ConsumerState<_HealthSection> createState() => _HealthSectionState();
}

class _HealthSectionState extends ConsumerState<_HealthSection> {
  String? _editingField;
  dynamic _editValue;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final pet = widget.pet;
    final l10n = AppLocalizations.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(HayPetSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.profileBasicInfo, style: HayPetTextStyles.title(context)),
            const SizedBox(height: HayPetSpacing.md),
            _healthRow(
                '绝育', _neuteredLabel(pet.neutered), 'neutered', pet.neutered),
            _healthRow(
                '过敏信息', pet.allergies ?? '无', 'allergies', pet.allergies),
            _healthRow('病史', pet.medicalHistory ?? '无', 'medicalHistory',
                pet.medicalHistory),
          ],
        ),
      ),
    );
  }

  Widget _healthRow(
      String label, String value, String field, Object? rawValue) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(label,
                style: TextStyle(
                    fontSize: 12, color: HayPetText.secondary(context))),
          ),
          Expanded(
            child: _editingField == field
                ? Row(
                    children: [
                      Expanded(
                        child: field == 'neutered'
                            ? Wrap(
                                spacing: 6,
                                children: [
                                  for (final option in [true, false, null])
                                    ChoiceChip(
                                      label: Text(_neuteredLabel(option)),
                                      selected: _editValue == option,
                                      onSelected: _saving
                                          ? null
                                          : (_) => setState(
                                              () => _editValue = option),
                                    ),
                                ],
                              )
                            : TextField(
                                enabled: !_saving,
                                controller: TextEditingController(
                                    text: _editValue?.toString() ?? ''),
                                onChanged: (v) =>
                                    setState(() => _editValue = v),
                                autofocus: true,
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 8),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                      ),
                      IconButton(
                        onPressed:
                            _saving ? null : () => _saveHealthField(field),
                        icon: const Icon(Icons.check, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  )
                : InkWell(
                    onTap: _saving
                        ? null
                        : () => setState(() {
                              _editingField = field;
                              _editValue = rawValue;
                            }),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            value,
                            style: TextStyle(
                              color: HayPetText.primary(context),
                            ),
                          ),
                        ),
                        Icon(Icons.edit_outlined,
                            size: 14, color: HayPetText.tertiary(context)),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveHealthField(String field) async {
    if (_saving) return;
    final pet = widget.pet;
    setState(() => _saving = true);
    try {
      final saved = await _savePetUpdate(
        context,
        ref,
        pet,
        PetDraft(
          name: pet.name,
          type: pet.type,
          species: pet.species,
          color: pet.color,
          gender: pet.gender,
          birthDate: pet.birthDate,
          contractDate: pet.contractDate,
          bandNumber: pet.bandNumber,
          birthplace: pet.birthplace,
          breeder: pet.breeder,
          avatarUrl: pet.avatarUrl,
          coverUrl: pet.coverUrl,
          notes: pet.notes,
          personalityTags: pet.personalityTags,
          habitTags: pet.habitTags,
          neutered: field == 'neutered' ? _editValue as bool? : pet.neutered,
          allergies: field == 'allergies'
              ? _emptyToNull(_editValue?.toString() ?? '')
              : pet.allergies,
          medicalHistory: field == 'medicalHistory'
              ? _emptyToNull(_editValue?.toString() ?? '')
              : pet.medicalHistory,
        ),
      );
      if (saved && mounted && widget.pet.id == pet.id) {
        setState(() {
          _editingField = null;
          _editValue = null;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

String _neuteredLabel(bool? value) => switch (value) {
      true => '是',
      false => '否',
      null => '未设置',
    };

// ============ Empty State ============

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
            Icon(Icons.pets,
                size: 64, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: HayPetSpacing.md),
            Text(
              '还没有宠物档案',
              style: TextStyle(
                color: HayPetText.primary(context),
                fontSize: 18,
              ),
            ),
            const SizedBox(height: HayPetSpacing.md),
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

// ============ Pet Form Sheet ============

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
  late final TextEditingController _bandNumberController;
  late final TextEditingController _birthplaceController;
  late final TextEditingController _breederController;
  late final TextEditingController _notesController;
  late String _type;
  late String _gender;
  late String? _avatarUrl;
  bool _saving = false;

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
    _bandNumberController = TextEditingController(text: pet?.bandNumber ?? '');
    _birthplaceController = TextEditingController(text: pet?.birthplace ?? '');
    _breederController = TextEditingController(text: pet?.breeder ?? '');
    _notesController = TextEditingController(text: pet?.notes ?? '');
    _type = pet?.type ?? 'parrot';
    _gender = pet?.gender ?? 'unknown';
    _avatarUrl = pet?.avatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _speciesController.dispose();
    _colorController.dispose();
    _birthDateController.dispose();
    _contractDateController.dispose();
    _bandNumberController.dispose();
    _birthplaceController.dispose();
    _breederController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final current = DateTime.tryParse(controller.text);
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(1990),
      lastDate: DateTime.now(),
      helpText: '选择日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null && mounted) controller.text = _formatDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final config = ref.watch(petConfigProvider).config;
    final typeOptions = [...config.enabledTypes];
    if (!typeOptions.any((item) => item.id == _type)) {
      if (widget.pet != null && _type == widget.pet!.type) {
        typeOptions.add(config.typeById(_type) ??
            PetTypeConfig(id: _type, label: _type, enabled: false));
      } else {
        _type = typeOptions.firstOrNull?.id ?? 'parrot';
      }
    }
    final breedOptions = [...config.breedsForType(_type)];
    final storedBreedId = _emptyToNull(_speciesController.text);
    final selectedBreed = config.breedById(storedBreedId);
    final selectedBreedId = selectedBreed?.id ?? storedBreedId;
    if (selectedBreedId != null &&
        !breedOptions.any((item) => item.id == selectedBreedId)) {
      breedOptions.add(selectedBreed ??
          PetBreedConfig(
              id: selectedBreedId,
              type: _type,
              label: storedBreedId!,
              enabled: false));
    }
    final colorOptions = [...config.colorsForBreed(selectedBreed)];
    final avatarPresets = config.avatarPresets;
    final selectedColorId = _emptyToNull(_colorController.text);
    if (selectedColorId != null &&
        !colorOptions.any((item) => item.id == selectedColorId)) {
      colorOptions.add(config.colorById(selectedColorId) ??
          PetColorConfig(id: selectedColorId, label: selectedColorId));
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.pet == null ? '添加宠物' : '编辑档案',
                style: TextStyle(
                  color: HayPetText.primary(context),
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                )),
            const SizedBox(height: 16),
            TextField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: '名字')),
            const SizedBox(height: 12),
            Text('预设头像', style: HayPetTextStyles.title(context)),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.9,
              ),
              itemCount: avatarPresets.length,
              itemBuilder: (context, index) {
                final preset = avatarPresets[index];
                return _DefaultAvatarTile(
                  name: preset.name,
                  asset: preset.asset,
                  selected: _avatarUrl == preset.asset,
                  onTap: () => setState(() => _avatarUrl = preset.asset),
                );
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('pet-type-$_type'),
              initialValue: _type,
              decoration: const InputDecoration(labelText: '类型'),
              items: [
                for (final type in typeOptions)
                  DropdownMenuItem(value: type.id, child: Text(type.label)),
              ],
              onChanged: (v) => setState(() {
                _type = v ?? typeOptions.firstOrNull?.id ?? 'parrot';
                _speciesController.clear();
                _colorController.clear();
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('pet-breed-$_type-$selectedBreedId'),
              initialValue:
                  breedOptions.any((item) => item.id == selectedBreedId)
                      ? selectedBreedId
                      : null,
              decoration: const InputDecoration(labelText: '品种'),
              items: [
                for (final breed in breedOptions)
                  DropdownMenuItem(value: breed.id, child: Text(breed.label)),
              ],
              onChanged: (v) => setState(() {
                _speciesController.text = v ?? '';
                _colorController.clear();
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('pet-color-$selectedBreedId-$selectedColorId'),
              initialValue:
                  colorOptions.any((item) => item.id == selectedColorId)
                      ? selectedColorId
                      : null,
              decoration: const InputDecoration(labelText: '颜色'),
              items: [
                for (final color in colorOptions)
                  DropdownMenuItem(value: color.id, child: Text(color.label)),
              ],
              onChanged: (v) => setState(() => _colorController.text = v ?? ''),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _gender,
              decoration: const InputDecoration(labelText: '性别'),
              items: const [
                DropdownMenuItem(value: 'unknown', child: Text('未知')),
                DropdownMenuItem(value: 'male', child: Text('男孩')),
                DropdownMenuItem(value: 'female', child: Text('女孩')),
              ],
              onChanged: (v) => setState(() => _gender = v ?? 'unknown'),
            ),
            const SizedBox(height: 12),
            TextField(
                controller: _birthDateController,
                readOnly: true,
                onTap: () => _pickDate(_birthDateController),
                decoration: InputDecoration(
                  labelText: '生日',
                  suffixIcon: IconButton(
                    tooltip: '清除生日',
                    icon: const Icon(Icons.clear),
                    onPressed: () =>
                        setState(() => _birthDateController.clear()),
                  ),
                )),
            const SizedBox(height: 12),
            TextField(
                controller: _contractDateController,
                readOnly: true,
                onTap: () => _pickDate(_contractDateController),
                decoration: InputDecoration(
                  labelText: '开始饲养',
                  suffixIcon: IconButton(
                    tooltip: '清除开始饲养日期',
                    icon: const Icon(Icons.clear),
                    onPressed: () =>
                        setState(() => _contractDateController.clear()),
                  ),
                )),
            const SizedBox(height: 12),
            TextField(
                controller: _bandNumberController,
                decoration: const InputDecoration(labelText: '脚环号')),
            const SizedBox(height: 12),
            TextField(
                controller: _birthplaceController,
                decoration: const InputDecoration(labelText: '出生地')),
            const SizedBox(height: 12),
            TextField(
                controller: _breederController,
                decoration: const InputDecoration(labelText: '繁育人')),
            const SizedBox(height: 12),
            TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: '备注')),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saving ? null : _submit,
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
    if (_saving) return;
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
      bandNumber: _emptyToNull(_bandNumberController.text),
      birthplace: _emptyToNull(_birthplaceController.text),
      breeder: _emptyToNull(_breederController.text),
      avatarUrl: _avatarUrl,
      coverUrl: widget.pet?.coverUrl,
      notes: _emptyToNull(_notesController.text),
      personalityTags: widget.pet?.personalityTags ?? const [],
      habitTags: widget.pet?.habitTags ?? const [],
      neutered: widget.pet?.neutered,
      allergies: widget.pet?.allergies,
      medicalHistory: widget.pet?.medicalHistory,
    );
    final notifier = ref.read(petStateProvider.notifier);
    bool isCurrent() =>
        mounted && identical(ref.read(petStateProvider.notifier), notifier);
    var completed = false;
    setState(() => _saving = true);
    try {
      if (widget.pet == null) {
        await notifier.addPet(draft);
      } else {
        await notifier.updatePet(widget.pet!.id, draft);
        if (!mounted || !isCurrent()) return;
        await _logProfileChanges(ref, widget.pet!, draft);
      }
      if (!mounted || !isCurrent()) return;
      final warning = ref.read(petStateProvider).error;
      if (warning != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(warning)),
        );
      }
      completed = true;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted || !isCurrent()) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(userFacingError(error, fallback: '宠物档案保存失败，请重试'))),
      );
    } finally {
      if (mounted && !completed) setState(() => _saving = false);
    }
  }
}

// ============ Helpers ============

Future<bool> _savePetUpdate(
  BuildContext context,
  WidgetRef ref,
  Pet pet,
  PetDraft draft,
) async {
  final notifier = ref.read(petStateProvider.notifier);
  bool isCurrent() =>
      context.mounted &&
      identical(ref.read(petStateProvider.notifier), notifier) &&
      ref.read(petStateProvider).activePet?.id == pet.id;
  if (!isCurrent()) return false;
  try {
    await notifier.updatePet(pet.id, draft);
    return isCurrent();
  } catch (error) {
    if (context.mounted && isCurrent()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(userFacingError(error, fallback: '宠物档案保存失败，请重试'))),
      );
    }
    return false;
  }
}

String _descriptionForPet(Pet pet, PetConfig config) {
  final parts = [
    _typeLabel(pet.type, config),
    _breedLabel(pet.species, config),
    _colorLabel(pet.color, config),
  ].whereType<String>().where((p) => p.isNotEmpty);
  return parts.join(' · ');
}

String _typeLabel(String type, [PetConfig? config]) {
  return config?.typeById(type)?.label ??
      switch (type) {
        'parrot' => '鹦鹉',
        'cat' => '猫',
        'dog' => '狗',
        'bird' => '鸟',
        'fish' => '鱼',
        'rabbit' => '兔',
        'hamster' => '仓鼠',
        _ => '其他',
      };
}

String _breedLabel(String? breed, PetConfig config) {
  if (breed == null || breed.isEmpty) return '';
  return config.breedById(breed)?.label ?? breed;
}

String _colorLabel(String? color, PetConfig config) {
  if (color == null || color.isEmpty) return '';
  return config.colorById(color)?.label ?? color;
}

String _optionLabel(String value, PetConfig? config) {
  if (config == null) return _typeLabel(value);
  return config.typeById(value)?.label ??
      config.breedById(value)?.label ??
      config.colorById(value)?.label ??
      value;
}

String _genderLabel(String gender) {
  return switch (gender) {
    'male' => '男孩',
    'female' => '女孩',
    _ => '未知',
  };
}

String? _emptyToNull(String v) => v.trim().isEmpty ? null : v.trim();

String _formatDate(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

dynamic _profileFieldValue(Pet pet, String field) {
  return switch (field) {
    'name' => pet.name,
    'type' => pet.type,
    'species' => pet.species,
    'color' => pet.color,
    'gender' => pet.gender,
    'birthDate' => pet.birthDate,
    'contractDate' => pet.contractDate,
    'bandNumber' => pet.bandNumber,
    'birthplace' => pet.birthplace,
    'breeder' => pet.breeder,
    'avatarUrl' => pet.avatarUrl,
    'coverUrl' => pet.coverUrl,
    'notes' => pet.notes,
    _ => null,
  };
}

dynamic _draftFieldValue(PetDraft draft, String field) {
  return switch (field) {
    'name' => draft.name,
    'type' => draft.type,
    'species' => draft.species,
    'color' => draft.color,
    'gender' => draft.gender,
    'birthDate' => draft.birthDate,
    'contractDate' => draft.contractDate,
    'bandNumber' => draft.bandNumber,
    'birthplace' => draft.birthplace,
    'breeder' => draft.breeder,
    'avatarUrl' => draft.avatarUrl,
    'coverUrl' => draft.coverUrl,
    'notes' => draft.notes,
    _ => null,
  };
}

String _profileFieldLabel(String field) {
  return switch (field) {
    'name' => '名字',
    'type' => '类型',
    'species' => '品种',
    'color' => '颜色',
    'gender' => '性别',
    'birthDate' => '生日',
    'contractDate' => '开始饲养',
    'bandNumber' => '脚环号',
    'birthplace' => '出生地',
    'breeder' => '繁育人',
    'avatarUrl' => '头像',
    'coverUrl' => '封面',
    'notes' => '备注',
    _ => field,
  };
}

String _auditValue(String field, dynamic value) {
  final text = value?.toString().trim() ?? '';
  if (field == 'avatarUrl' || field == 'coverUrl') {
    return text.isEmpty ? '未设置' : '已设置';
  }
  if (text.isEmpty) return '空';
  return switch (field) {
    'type' => _typeLabel(text),
    'gender' => _genderLabel(text),
    _ => text,
  };
}

bool _auditEqual(dynamic oldValue, dynamic newValue) {
  return (oldValue?.toString().trim() ?? '') ==
      (newValue?.toString().trim() ?? '');
}

Future<void> _logProfileChange(
  WidgetRef ref, {
  required String field,
  required dynamic oldValue,
  required dynamic newValue,
}) async {
  if (_auditEqual(oldValue, newValue)) return;
  final label = _profileFieldLabel(field);
  try {
    await ref.read(eventStateProvider.notifier).addRecord(
          EventDraft(
            recordType: 'profile_change',
            description: '更新$label',
            date: DateTime.now().toIso8601String(),
            notes:
                '$label: ${_auditValue(field, oldValue)} → ${_auditValue(field, newValue)}',
            eventCategory: 'system',
          ),
        );
  } catch (_) {
    // 审计日志失败不应阻断档案保存。
  }
}

Future<void> _logProfileChanges(
  WidgetRef ref,
  Pet oldPet,
  PetDraft draft,
) async {
  const fields = [
    'name',
    'type',
    'species',
    'color',
    'gender',
    'birthDate',
    'contractDate',
    'bandNumber',
    'birthplace',
    'breeder',
    'avatarUrl',
    'coverUrl',
    'notes',
  ];
  final changes = <String>[];
  for (final field in fields) {
    final oldValue = _profileFieldValue(oldPet, field);
    final newValue = _draftFieldValue(draft, field);
    if (_auditEqual(oldValue, newValue)) continue;
    final label = _profileFieldLabel(field);
    changes.add(
      '$label: ${_auditValue(field, oldValue)} → ${_auditValue(field, newValue)}',
    );
  }
  if (changes.isEmpty) return;
  try {
    await ref.read(eventStateProvider.notifier).addRecord(
          EventDraft(
            recordType: 'profile_change',
            description: changes.length == 1 ? '更新档案' : '批量更新档案',
            date: DateTime.now().toIso8601String(),
            notes: changes.join('\n'),
            eventCategory: 'system',
          ),
        );
  } catch (_) {
    // 审计日志失败不应阻断档案保存。
  }
}
