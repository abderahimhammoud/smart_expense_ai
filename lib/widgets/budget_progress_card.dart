import '../language.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/budget_calc.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class BudgetProgressCard extends StatelessWidget {
  const BudgetProgressCard({
    super.key,
    required this.budgetInfo,
    this.onSetBudget,
    this.showAmounts = true,
  });

  final BudgetInfo budgetInfo;
  final bool showAmounts;
  final VoidCallback? onSetBudget;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (color, icon, message) = switch (budgetInfo.status) {
      BudgetStatus.ok => (
        colors.budgetSuccess,
        Icons.check_circle_outline,
        context.tr('Budget maîtrisé'),
      ),
      BudgetStatus.warning => (
        colors.budgetWarning,
        Icons.warning_amber_rounded,
        context.tr('Attention au budget'),
      ),
      BudgetStatus.exceeded => (
        colors.error,
        Icons.error_outline,
        context.tr('Budget dépassé'),
      ),
      BudgetStatus.none => (
        colors.onSurfaceVariant,
        Icons.account_balance_wallet_outlined,
        context.tr('Aucun budget défini pour ce mois.'),
      ),
    };
    final styles = Theme.of(context).textTheme;
    final ratio = budgetInfo.ratio;
    final percent = ratio == null
        ? null
        : '${NumberFormat('0.##', 'fr').format(ratio * 100)} %';

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showAmounts) ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: kSpace8,
            children: [
              Semantics(
                header: true,
                child: Text(
                  context.tr('Progression du budget'),
                  style: styles.titleMedium,
                ),
              ),
              if (percent != null)
                ExcludeSemantics(
                  child: Text(
                    percent,
                    style: styles.titleLarge?.copyWith(
                      color: colors.budgetPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: kSpace8),
        ],
        if (budgetInfo.hasBudget) ...[
          Semantics(
            label: fillMessage(context.tr('Budget consommé à {0}'), [percent]),
            container: true,
            excludeSemantics: true,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: ratio!.clamp(0.0, 1.0)),
              duration: AppMotion.duration(context, AppMotion.progress),
              curve: Curves.easeOut,
              builder: (context, value, child) => LinearProgressIndicator(
                value: AppMotion.reduced(context)
                    ? ratio.clamp(0.0, 1.0)
                    : value,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
                minHeight: 8,
                borderRadius: BorderRadius.circular(kSpace8),
              ),
            ),
          ),
          const SizedBox(height: kSpace8),
        ],
        if (showAmounts) ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: kSpace24,
            runSpacing: kSpace8,
            children: [
              _amount(styles, context.tr('Dépensé'), budgetInfo.spent),
              if (budgetInfo.hasBudget)
                _amount(
                  styles,
                  context.tr('Budget mensuel'),
                  budgetInfo.limit!,
                ),
            ],
          ),
          const SizedBox(height: kSpace16),
        ],
        Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: kSpace8),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: kSpace8,
                children: [
                  Text(message, style: styles.titleSmall),
                  if (!showAmounts && percent != null)
                    ExcludeSemantics(
                      child: Text(percent, style: styles.titleSmall),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (showAmounts && budgetInfo.hasBudget)
          Padding(
            padding: const EdgeInsets.only(left: kSpace24 + kSpace8),
            child: Text(_balanceLabel(context), style: styles.bodyMedium),
          )
        else if (!budgetInfo.hasBudget && onSetBudget != null)
          OutlinedButton(
            onPressed: onSetBudget,
            child: Text(context.tr('Définir un budget')),
          ),
      ],
    );
    if (!showAmounts) return content;
    return Card(
      child: Padding(padding: const EdgeInsets.all(kSpace16), child: content),
    );
  }

  Widget _amount(TextTheme styles, String label, double value) {
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: styles.bodySmall),
          Text(formatMad(value), style: styles.titleSmall),
        ],
      ),
    );
  }

  String _balanceLabel(BuildContext context) {
    final amount = formatMad(budgetInfo.remaining!.abs())
        .replaceFirst(',00 MAD', ' MAD');
    return budgetInfo.isExceeded
        ? '${context.tr('Dépassement de')} $amount'
        : '${context.tr('Reste')} $amount';
  }
}
