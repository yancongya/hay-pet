import 'package:flutter/material.dart';
import '../../theme/tokens.dart';

class AppEmpty extends StatelessWidget {
  const AppEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String? description;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: HayPetText.secondary(context)),
            const SizedBox(height: HayPetSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: HayPetText.primary(context),
              ),
            ),
            if (description != null) ...[
              const SizedBox(height: HayPetSpacing.xs),
              Text(
                description!,
                style: TextStyle(
                  fontSize: 13,
                  color: HayPetText.secondary(context),
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: HayPetSpacing.lg),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: HayPetSpacing.sm,
                runSpacing: HayPetSpacing.sm,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
