import '../language.dart';

import 'package:flutter/material.dart';

import '../services/budget_calc.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'budget_progress_card.dart';

class FinancialOverviewCard extends StatelessWidget {
  const FinancialOverviewCard({
    super.key,
    required this.info,
    this.daily,
    this.simple = false,
    required this.hidden,
    required this.onToggle,
  });
  final BudgetInfo info;
  final String? daily;
  final bool simple;
  final bool hidden;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    Widget amount(double? value, TextStyle? style) {
      if (value == null) return Text(context.tr('Non défini'), style: style);
      if (hidden) {
        return Text(
          '••••',
          semanticsLabel: context.tr('Montant masqué'),
          style: style,
        );
      }
      return Reveal(
        key: ValueKey(value),
        distance: 4,
        child: FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(formatMad(value), style: style),
        ),
      );
    }

    Widget metric(String label, double? value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        const SizedBox(height: kSpace4),
        amount(value, text.titleMedium),
      ],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          kSpace20,
          kSpace12,
          kSpace16,
          kSpace20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(kSpace8),
                  child: const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 20,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(width: kSpace12),
                Expanded(
                  child: Text(
                    context.tr(
                      info.hasBudget ? 'Budget restant' : 'Total dépensé',
                    ),
                    style: text.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: hidden
                      ? context.tr('Afficher les montants')
                      : context.tr('Masquer les montants'),
                  onPressed: onToggle,
                  icon: Icon(
                    hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: kSpace4),
            amount(
              info.hasBudget ? info.remaining : info.spent,
              info.hasBudget
                  ? text.displaySmall?.copyWith(
                      color: info.isExceeded ? colors.error : colors.onSurface,
                    )
                  : text.headlineSmall,
            ),
            if (!simple && !hidden) ...[
              const SizedBox(height: kSpace12),
              BudgetProgressCard(budgetInfo: info, showAmounts: false),
            ],
            if (!simple && info.hasBudget) ...[
              const SizedBox(height: kSpace12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: kSpace12,
                runSpacing: kSpace12,
                children: [
                  metric(context.tr('Total dépensé'), info.spent),
                  metric(context.tr('Budget mensuel'), info.limit),
                ],
              ),
              if (daily != null && !hidden) ...[
                const Divider(height: kSpace24),
                Row(
                  children: [
                    Icon(Icons.today_outlined, color: colors.primary, size: 20),
                    const SizedBox(width: kSpace8),
                    Expanded(child: Text(daily!, style: text.titleSmall)),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
