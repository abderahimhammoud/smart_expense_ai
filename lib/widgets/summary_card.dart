import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Displays a financial summary with a title, value and icon.
/// Its accent color can be customized for different indicators.
class SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const SummaryCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Les écrans existants peuvent encore fournir les accents de la palette claire.
    final colors = theme.colorScheme;
    final accent = switch (color) {
      AppTheme.primaryColor => colors.budgetPrimary,
      AppTheme.secondaryColor => colors.secondary,
      AppTheme.successColor => colors.budgetSuccess,
      AppTheme.errorColor => colors.error,
      AppTheme.warningColor => colors.budgetWarning,
      _ => color,
    };

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Wrap(
          spacing: kSpace16,
          runSpacing: kSpace8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(kSpace16),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 28),
            ),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: theme.textTheme.bodyMedium),

                const SizedBox(height: kSpace8),

                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
