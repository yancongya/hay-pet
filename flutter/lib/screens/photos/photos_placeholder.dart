import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/pet_providers.dart';
import '../../providers/unified_records_provider.dart';
import '../../theme/tokens.dart';
import '../../widgets/common/app_empty.dart';
import '../../widgets/common/section_card.dart';

class PhotosPlaceholder extends ConsumerWidget {
  const PhotosPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petStateProvider).activePet;
    final recordImages = ref
        .watch(unifiedRecordsProvider)
        .expand((record) => record.images)
        .where((image) => image.trim().isNotEmpty)
        .toList();

    if (pet == null) {
      return const AppEmpty(
        icon: Icons.photo_library_outlined,
        title: '先选择一只宠物，再查看相册。',
      );
    }

    final cover = pet.coverUrl;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '相册首页',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                '${pet.name} 的封面、头像和后续照片会统一放在这里。',
                style: TextStyle(color: HayPetText.secondary(context)),
              ),
              const SizedBox(height: 16),
              AspectRatio(
                aspectRatio: 16 / 9,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(HayPetRadius.lg),
                  child: cover == null || cover.isEmpty
                      ? Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Theme.of(context).colorScheme.primary,
                                Theme.of(context).colorScheme.primaryContainer,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                right: 16,
                                top: 16,
                                child: Icon(
                                  Icons.photo_camera_outlined,
                                  size: 72,
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              Positioned(
                                left: 16,
                                bottom: 16,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '还没有封面',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '添加封面后，这里会变成首页主视觉。',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.88),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      : Image.network(
                          cover,
                          fit: BoxFit.cover,
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: HayPetSpacing.lg),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '照片占位',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 12),
              if (recordImages.isEmpty)
                const AppEmpty(
                  icon: Icons.add_photo_alternate_outlined,
                  title: '还没有从记录同步的照片。',
                )
              else
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1,
                  children: recordImages.take(9).map((image) {
                    return Container(
                      decoration: BoxDecoration(
                        color: HayPetSurface.elevated(context),
                        borderRadius: BorderRadius.circular(HayPetRadius.lg),
                        border: Border.all(color: HayPetBorder.card(context)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.network(
                        image,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: HayPetText.tertiary(context),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
