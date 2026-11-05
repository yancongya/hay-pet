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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final hasCover = pet?.coverUrl != null && pet!.coverUrl!.isNotEmpty;
    final subtitle =
        pet != null ? '今天 ${pet!.name} 一切安好~' : '先添加一只宠物，开始记录它的成长故事';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 128,
        padding: const EdgeInsets.fromLTRB(
            HayPetSpacing.xl, 28, HayPetSpacing.xl, 28),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.xl),
          gradient: hasCover
              ? null
              : LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF2A2520), const Color(0xFF1E1A16)]
                      : [primary, Color.lerp(primary, Colors.orange, 0.3)!],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
        ),
        child: Stack(
          children: [
            if (hasCover)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(HayPetRadius.xl),
                  child: MediaImage(
                    pet!.coverUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            if (hasCover)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(HayPetRadius.xl),
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.6),
                        Colors.black.withValues(alpha: 0.3),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      '你好，铲屎官！',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: HayPetSpacing.xs),
                    Text(subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 15,
                          height: 1.2,
                        )),
                  ],
                ),
              ),
            ),
            if (!hasCover)
              Positioned(
                right: 20,
                top: 0,
                bottom: 0,
                child: Icon(
                  Icons.pets,
                  size: 72,
                  color: Colors.white.withValues(alpha: 0.15),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
