import '../language.dart';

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

    switch (budgetInfo.alert) {
      case BudgetAlert.none:
        return const SizedBox.shrink();
      case BudgetAlert.warning:
      case BudgetAlert.nearLimit:
      case BudgetAlert.reached:
        final ratio = budgetInfo.ratio;
        if (ratio == null) return const SizedBox.shrink();
        color = colors.budgetWarning;
        icon = Icons.warning_amber_rounded;
        if (budgetInfo.alert == BudgetAlert.reached) {
          title = context.tr('Budget entièrement consommé');
          message = context.tr(
            'Vous avez utilisé 100 % de votre budget mensuel. Toute dépense supplémentaire entraînera un dépassement.',
          );
        } else {
          final percent = NumberFormat('0.##', 'fr').format(ratio * 100);
          title = context.tr(
            budgetInfo.alert == BudgetAlert.nearLimit
                ? 'Budget presque épuisé'
                : 'Attention !',
          );
          message = context
              .tr(
                'Vous avez utilisé {percent} % de votre budget. Il vous reste {amount} pour ce mois.',
              )
              .replaceAll('{percent}', percent)
              .replaceAll('{amount}', formatMad(remaining));
        }
      case BudgetAlert.exceeded:
        color = colors.error;
        icon = Icons.error_outline;
        title = context.tr('Budget dépassé !');
        message = context
            .tr('Vous avez dépassé votre budget mensuel de {amount}.')
            .replaceAll('{amount}', formatMad(remaining.abs()));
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
