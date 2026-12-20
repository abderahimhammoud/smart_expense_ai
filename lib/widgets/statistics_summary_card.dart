import '../language.dart';

import 'package:flutter/material.dart';

import '../services/statistics_period.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class StatisticsSummaryCard extends StatelessWidget {
  const StatisticsSummaryCard({
    super.key,
    required this.stats,
    required this.previous,
    this.monthlyLimit,
  });
  final double? monthlyLimit;
  final PeriodStats stats, previous;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final comparison = stats.comparison(previous);
    final days = comparison.days;
    final delta = comparison.current - comparison.baseline;
    final ink = colors.onPrimary;
    final reference = context.month(previous.period.label);
    final comparisonLabel = days == null
        ? '${context.tr("Référence")} · $reference'
        : fillMessage(context.tr('Jours 1 à {0} · {1}'), [days, reference]);
    return Container(
      padding: const EdgeInsets.all(kSpace16),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: AppRadii.card,
      ),
      child: DefaultTextStyle(
        style: theme.textTheme.bodyMedium!.copyWith(color: ink),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: kSpace8,
              children: [
                Text(context.tr('Total dépensé')),
                Text(
                  fillMessage(
                    context.tr(
                      stats.expenses.length > 1
                          ? '{0} transactions'
                          : '{0} transaction',
                    ),
                    [stats.expenses.length],
                  ),
                ),
              ],
            ),
            const SizedBox(height: kSpace4),
            Reveal(
              key: ValueKey((stats.period.start, stats.total)),
              distance: 4,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatMad(stats.total),
                    style: theme.textTheme.displaySmall?.copyWith(color: ink),
                  ),
                ),
              ),
            ),
            if (monthlyLimit != null)
              Text(
                '${context.tr("Budget mensuel")} · ${formatMad(monthlyLimit!)}',
              ),
            if (comparison.baseline > 0) ...[
              const SizedBox(height: kSpace8),
              Wrap(
                spacing: kSpace8,
                runSpacing: kSpace4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: delta <= 0 ? AppColors.lime : AppColors.ai,
                      borderRadius: AppRadii.small,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: kSpace8,
                        vertical: kSpace4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            delta > 0
                                ? Icons.trending_up
                                : delta < 0
                                ? Icons.trending_down
                                : Icons.trending_flat,
                            color: AppColors.ink,
                            size: 18,
                          ),
                          const SizedBox(width: kSpace4),
                          Flexible(
                            child: Text(
                              changeLabel(
                                comparison.current,
                                comparison.baseline,
                              ),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    comparisonLabel,
                    style: theme.textTheme.bodySmall?.copyWith(color: ink),
                  ),
                ],
              ),
            ],
            if (stats.expenses.isNotEmpty) ...[
              Divider(height: kSpace24, color: ink.withValues(alpha: .24)),
              LayoutBuilder(
                builder: (context, box) {
                  final stacked =
                      box.maxWidth <
                      MediaQuery.textScalerOf(context).scale(270);
                  return Wrap(
                    spacing: kSpace8,
                    runSpacing: kSpace8,
                    children: [
                      for (final (label, value) in [
                        (
                          '${context.tr('Par jour')} · ${stats.elapsedDays} ${context.tr('j')}',
                          stats.daily,
                        ),
                        (context.tr('Par transaction'), stats.average),
                      ])
                        SizedBox(
                          width: stacked
                              ? box.maxWidth
                              : (box.maxWidth - kSpace8) / 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: ink,
                                ),
                              ),
                              Text(
                                formatMad(value),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
