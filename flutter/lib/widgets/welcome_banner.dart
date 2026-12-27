import 'package:flutter/material.dart';
import '../models/pet.dart';
import '../theme/tokens.dart';
import 'common/media_image.dart';

class WelcomeBanner extends StatelessWidget {
  const WelcomeBanner({
    super.key,
    required this.pet,
    this.onTap,
  });

  final Pet? pet;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasCover = pet?.coverUrl != null && pet!.coverUrl!.isNotEmpty;
    final subtitle =
        pet != null ? '今天 ${pet!.name} 一切安好~' : '先添加一只宠物，开始记录它的成长故事';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            if (hasCover)
              Positioned.fill(
                child: MediaImage(
                  pet!.coverUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: Color(0xFF303034)),
                ),
              ),
            if (hasCover)
              Positioned.fill(
                child: ColoredBox(color: Colors.black.withValues(alpha: .58)),
              ),
            if (!hasCover)
              Positioned(
                right: 18,
                top: 0,
                bottom: 0,
                child: Icon(Icons.pets,
                    size: 76, color: scheme.primary.withValues(alpha: .08)),
              ),
            Padding(
              padding: const EdgeInsets.all(HayPetSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('你好，铲屎官！',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(
                            color: hasCover ? Colors.white : scheme.onSurface,
                            fontWeight: FontWeight.w800,
                          )),
                  const SizedBox(height: HayPetSpacing.sm),
                  Text(subtitle,
                      style: TextStyle(
                        color:
                            hasCover ? Colors.white : scheme.onSurfaceVariant,
                        fontSize: 15,
                        height: 1.4,
                      )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
