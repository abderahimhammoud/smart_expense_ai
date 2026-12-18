import 'package:flutter/material.dart';

import '../services/statistics_period.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class StatisticsSummaryCard extends StatelessWidget {
  const StatisticsSummaryCard({
    super.key,
    required this.stats,
    required this.previous,
  });
  final PeriodStats stats, previous;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final delta = stats.total - previous.total;
    final peak = stats.peak;
    final items = [
      ('Transactions', '${stats.expenses.length}'),
      ('Par jour · ${stats.elapsedDays} j', formatMad(stats.daily)),
      ('Par transaction', formatMad(stats.average)),
      if (stats.categories.isNotEmpty) ('En tête', stats.categories.first.key),
      if (peak != null)
        ('Pic du ${formatDate(peak.key)}', formatMad(peak.value)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: AppRadii.card,
          ),
          child: Padding(
            padding: const EdgeInsets.all(kSpace20),
            child: DefaultTextStyle(
              style: theme.textTheme.bodyMedium!.copyWith(
                color: colors.onPrimary,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total dépensé'),
                  const SizedBox(height: kSpace4),
                  AnimatedSwitcher(
                    duration: AppMotion.duration(context),
                    child: Text(
                      formatMad(stats.total),
                      key: ValueKey((stats.period.start, stats.total)),
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: kSpace12),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: kSpace8,
                    children: [
                      Icon(
                        delta > 0
                            ? Icons.trending_up
                            : delta < 0
                            ? Icons.trending_down
                            : Icons.trending_flat,
                        color: colors.onPrimary,
                      ),
                      Text(
                        changeLabel(stats.total, previous.total),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Text('Référence complète · ${previous.period.label}'),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: kSpace12),
        LayoutBuilder(
          builder: (context, box) {
            final n =
                (box.maxWidth / MediaQuery.textScalerOf(context).scale(134))
                    .floor()
                    .clamp(1, items.length);
            return Wrap(
              spacing: kSpace8,
              runSpacing: kSpace8,
              children: [
                for (final (index, (label, value)) in items.indexed)
                  Container(
                    width: index == items.length - 1 && items.length % n == 1
                        ? box.maxWidth
                        : (box.maxWidth - (n - 1) * kSpace8) / n,
                    padding: const EdgeInsets.all(kSpace12),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: AppRadii.field,
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: theme.textTheme.bodySmall),
                        const SizedBox(height: kSpace4),
                        AnimatedSwitcher(
                          duration: AppMotion.duration(context),
                          child: Text(
                            value,
                            key: ValueKey(value),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: kSpace8),
        Text(
          'Moyenne sur les jours calendaires écoulés, jours sans dépense inclus.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
