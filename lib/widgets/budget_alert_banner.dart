import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/budget_calc.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class BudgetAlertBanner extends StatelessWidget {
  const BudgetAlertBanner({super.key, required this.budgetInfo});

  final BudgetInfo budgetInfo;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final remaining = budgetInfo.remaining;
    if (remaining == null) return const SizedBox.shrink();

    final Color color;
    final IconData icon;
    final String title;
    final String message;

    switch (budgetInfo.status) {
      case BudgetStatus.none:
      case BudgetStatus.ok:
        return const SizedBox.shrink();
      case BudgetStatus.warning:
        final ratio = budgetInfo.ratio;
        if (ratio == null) return const SizedBox.shrink();
        color = colors.budgetWarning;
        icon = Icons.warning_amber_rounded;
        if (remaining == 0) {
          title = 'Budget entièrement consommé';
          message = 'Vous avez utilisé 100 % de votre budget mensuel. Toute dépense supplémentaire entraînera un dépassement.';
        } else {
          final percent = NumberFormat('0.##', 'fr').format(ratio * 100);
          title = 'Attention !';
          message =
              'Vous avez utilisé $percent % de votre budget. Il vous reste ${formatMad(remaining)} pour ce mois.';
        }
      case BudgetStatus.exceeded:
        color = colors.error;
        icon = Icons.error_outline;
        title = 'Budget dépassé !';
        message =
            'Vous avez dépassé votre budget mensuel de ${formatMad(remaining.abs())}.';
    }

    final theme = Theme.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(top: kSpace8),
        padding: const EdgeInsets.all(kSpace16),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            color.withValues(alpha: 0.09),
            theme.colorScheme.surface,
          ),
          border: Border.all(color: color.withValues(alpha: 0.45)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Tooltip(
                  message: title,
                  excludeFromSemantics: true,
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: kSpace8),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: kSpace8),
            Text(message, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
